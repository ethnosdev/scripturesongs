import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:scripturesongs/models/lyrics_models.dart';
import 'package:scripturesongs/services/audio_manager.dart';
import 'package:scripturesongs/ui/theme/app_theme.dart';

class SyncedLyricsView extends StatefulWidget {
  final SyncedLyrics lyrics;
  final ValueListenable<ProgressBarState> progressListenable;
  final ValueChanged<Duration> onSeek;
  final double fontSize;
  final EdgeInsets horizontalPadding;
  final Color activeColor;
  final Color accentColor;
  final bool enableBlur;

  /// How far ahead of the exact vocal onset the next line begins gliding
  /// into focus so the eye lands on it right as it is sung.
  final Duration anticipation;

  const SyncedLyricsView({
    super.key,
    required this.lyrics,
    required this.progressListenable,
    required this.onSeek,
    this.fontSize = 24,
    this.horizontalPadding = const EdgeInsets.symmetric(horizontal: 28),
    this.activeColor = const Color(0xFFFAF5EC),
    this.accentColor = const Color(0xFFD4A359),
    this.enableBlur = true,
    this.anticipation = const Duration(milliseconds: 350),
  });

  @override
  State<SyncedLyricsView> createState() => _SyncedLyricsViewState();
}

class _SyncedLyricsViewState extends State<SyncedLyricsView> {
  final ScrollController _scrollController = ScrollController();
  final List<GlobalKey> _lineKeys = [];

  int _activeIndex = -1;
  bool _isUserScrolling = false;
  bool _showSnapPill = false;
  Timer? _snapBackTimer;

  int _indexForPosition(Duration position) {
    return widget.lyrics.activeIndexAt(position + widget.anticipation);
  }

  @override
  void initState() {
    super.initState();
    _rebuildKeys();
    _activeIndex = _indexForPosition(widget.progressListenable.value.current);
    widget.progressListenable.addListener(_onProgressChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToActive(animate: false);
    });
  }

  @override
  void didUpdateWidget(covariant SyncedLyricsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.progressListenable != widget.progressListenable) {
      oldWidget.progressListenable.removeListener(_onProgressChanged);
      widget.progressListenable.addListener(_onProgressChanged);
    }
    if (oldWidget.lyrics.versionId != widget.lyrics.versionId ||
        oldWidget.lyrics.lines.length != widget.lyrics.lines.length ||
        oldWidget.anticipation != widget.anticipation) {
      _rebuildKeys();
      _isUserScrolling = false;
      _showSnapPill = false;
      _snapBackTimer?.cancel();
      _activeIndex = _indexForPosition(widget.progressListenable.value.current);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToActive(animate: false);
      });
    }
  }

  void _rebuildKeys() {
    _lineKeys
      ..clear()
      ..addAll(List.generate(widget.lyrics.lines.length, (_) => GlobalKey()));
  }

  @override
  void dispose() {
    _snapBackTimer?.cancel();
    widget.progressListenable.removeListener(_onProgressChanged);
    _scrollController.dispose();
    super.dispose();
  }

  void _onProgressChanged() {
    final pos = widget.progressListenable.value.current;
    final nextIndex = _indexForPosition(pos);
    if (nextIndex == _activeIndex) return;
    if (!mounted) return;
    setState(() {
      _activeIndex = nextIndex;
    });
    if (!_isUserScrolling) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToActive(animate: true);
      });
    }
  }

  void _scrollToActive({required bool animate}) {
    if (!mounted || !_scrollController.hasClients) return;
    final targetIndex = _activeIndex < 0 ? 0 : _activeIndex;
    if (targetIndex >= _lineKeys.length) return;

    final ctx = _lineKeys[targetIndex].currentContext;
    if (ctx != null) {
      final renderObj = ctx.findRenderObject();
      if (renderObj != null) {
        final viewport = RenderAbstractViewport.maybeOf(renderObj);
        if (viewport != null) {
          final targetOffset = viewport
              .getOffsetToReveal(renderObj, 0.5)
              .offset
              .clamp(0.0, _scrollController.position.maxScrollExtent);
          if (animate) {
            _scrollController.animateTo(
              targetOffset,
              duration: const Duration(milliseconds: 360),
              curve: Curves.easeOutCubic,
            );
          } else {
            _scrollController.jumpTo(targetOffset);
          }
          return;
        }
      }
    }

    // Fallback when target item is offscreen and not yet built: estimate offset.
    final approxItemExtent = widget.fontSize * 1.32 + 24;
    final estimated = (targetIndex * approxItemExtent).clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );
    if (animate) {
      _scrollController.animateTo(
        estimated,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    } else {
      _scrollController.jumpTo(estimated);
    }
  }

  void _onLineTap(int index) {
    final line = widget.lyrics.lines[index];
    if (line.isInstrumental) return;
    HapticFeedback.selectionClick();
    _snapBackTimer?.cancel();
    setState(() {
      _activeIndex = index;
      _isUserScrolling = false;
      _showSnapPill = false;
    });
    widget.onSeek(Duration(milliseconds: line.startMs));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToActive(animate: true);
    });
  }

  void _snapToCurrentNow() {
    _snapBackTimer?.cancel();
    setState(() {
      _isUserScrolling = false;
      _showSnapPill = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToActive(animate: true);
    });
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification is UserScrollNotification) {
      if (notification.direction != ScrollDirection.idle) {
        _snapBackTimer?.cancel();
        if (!_isUserScrolling || !_showSnapPill) {
          setState(() {
            _isUserScrolling = true;
            _showSnapPill = true;
          });
        }
      } else {
        _scheduleSnapBack();
      }
    } else if (notification is ScrollEndNotification && _isUserScrolling) {
      _scheduleSnapBack();
    }
    return false;
  }

  void _scheduleSnapBack() {
    _snapBackTimer?.cancel();
    _snapBackTimer = Timer(const Duration(milliseconds: 3500), () {
      if (!mounted) return;
      setState(() {
        _isUserScrolling = false;
        _showSnapPill = false;
      });
      _scrollToActive(animate: true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final lines = widget.lyrics.lines;
    if (lines.isEmpty) {
      return const SizedBox.shrink();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final edgePadding = (constraints.maxHeight * 0.45).clamp(80.0, 420.0);

        return Stack(
          alignment: Alignment.center,
          children: [
            ShaderMask(
              shaderCallback: (rect) {
                return const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.white,
                    Colors.white,
                    Colors.transparent,
                  ],
                  stops: [0.0, 0.14, 0.86, 1.0],
                ).createShader(rect);
              },
              blendMode: BlendMode.dstIn,
              child: NotificationListener<ScrollNotification>(
                onNotification: _onScrollNotification,
                child: ListView.builder(
                  controller: _scrollController,
                  padding: EdgeInsets.only(
                    top: edgePadding,
                    bottom: edgePadding,
                    left: widget.horizontalPadding.left,
                    right: widget.horizontalPadding.right,
                  ),
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  itemCount: lines.length,
                  itemBuilder: (context, index) {
                    final line = lines[index];
                    final distance = (index - _activeIndex).abs();
                    final isActive = index == _activeIndex;
                    final isPast = index < _activeIndex;

                    final double scale;
                    final double opacity;
                    final double blurSigma;

                    if (_isUserScrolling) {
                      scale = isActive ? 1.0 : 0.92;
                      opacity = isActive ? 1.0 : 0.68;
                      blurSigma = 0.0;
                    } else if (isActive) {
                      scale = 1.0;
                      opacity = 1.0;
                      blurSigma = 0.0;
                    } else if (distance == 1) {
                      scale = 0.86;
                      opacity = isPast ? 0.38 : 0.45;
                      blurSigma = widget.enableBlur ? 0.6 : 0.0;
                    } else {
                      scale = 0.78;
                      opacity = 0.22;
                      blurSigma = (widget.enableBlur && distance <= 4)
                          ? 1.4
                          : 0.0;
                    }

                    final child = line.isInstrumental
                        ? _InterludeDots(
                            isActive: isActive,
                            color: widget.activeColor,
                          )
                        : _LyricTextLine(
                            text: line.text,
                            fontSize: widget.fontSize,
                            color: widget.activeColor,
                            onTap: () => _onLineTap(index),
                          );

                    return KeyedSubtree(
                      key: _lineKeys[index],
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          vertical: line.isInstrumental ? 10 : 9,
                        ),
                        child: AnimatedScale(
                          scale: scale,
                          duration: const Duration(milliseconds: 280),
                          curve: Curves.easeOutCubic,
                          child: AnimatedOpacity(
                            opacity: opacity,
                            duration: const Duration(milliseconds: 280),
                            curve: Curves.easeOutCubic,
                            child: TweenAnimationBuilder<double>(
                              tween: Tween<double>(end: blurSigma),
                              duration: const Duration(milliseconds: 240),
                              curve: Curves.easeOutCubic,
                              builder: (context, sigma, childWidget) {
                                if (sigma < 0.1) return childWidget!;
                                return ImageFiltered(
                                  imageFilter: ImageFilter.blur(
                                    sigmaX: sigma,
                                    sigmaY: sigma,
                                  ),
                                  child: childWidget,
                                );
                              },
                              child: child,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            // Subtle floating snap-back pill while peeking ahead/behind
            Positioned(
              bottom: 18,
              child: AnimatedOpacity(
                opacity: _showSnapPill ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 220),
                child: IgnorePointer(
                  ignoring: !_showSnapPill,
                  child: Material(
                    color: Colors.black.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(999),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: _snapToCurrentNow,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: widget.activeColor.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.my_location_rounded,
                              size: 14,
                              color: widget.accentColor,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Sync to current',
                              style: TextStyle(
                                fontFamily: AppTheme.bodyFont,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: widget.activeColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _LyricTextLine extends StatelessWidget {
  final String text;
  final double fontSize;
  final Color color;
  final VoidCallback onTap;

  const _LyricTextLine({
    required this.text,
    required this.fontSize,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        splashColor: color.withValues(alpha: 0.12),
        highlightColor: color.withValues(alpha: 0.06),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: AppTheme.bodyFont,
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
              height: 1.28,
              letterSpacing: -0.3,
              color: color,
            ),
          ),
        ),
      ),
    );
  }
}

class _InterludeDots extends StatefulWidget {
  final bool isActive;
  final Color color;

  const _InterludeDots({required this.isActive, required this.color});

  @override
  State<_InterludeDots> createState() => _InterludeDotsState();
}

class _InterludeDotsState extends State<_InterludeDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    if (widget.isActive) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant _InterludeDots oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.isActive && _controller.isAnimating) {
      _controller.stop();
      _controller.reset();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      child: Center(
        child: SizedBox(
          height: widget.isActive ? 28 : 14,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(3, (i) {
                  double scale = 0.8;
                  double opacity = 0.35;
                  if (widget.isActive) {
                    final phase = (_controller.value - i * 0.16) % 1.0;
                    final wave = 0.5 - 0.5 * (phase * 2 - 1).abs();
                    scale = 0.82 + wave * 0.42;
                    opacity = 0.36 + wave * 0.64;
                  }
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Transform.scale(
                      scale: scale,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: widget.color.withValues(alpha: opacity),
                        ),
                      ),
                    ),
                  );
                }),
              );
            },
          ),
        ),
      ),
    );
  }
}
