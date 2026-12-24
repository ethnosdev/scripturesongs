import 'dart:math' as math;

import 'package:audio_video_progress_bar/audio_video_progress_bar.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:material_ui/material_ui.dart';
import 'package:scripturesongs/models/catalog_models.dart';
import 'package:scripturesongs/models/lyrics_models.dart';
import 'package:scripturesongs/services/audio_manager.dart';
import 'package:scripturesongs/services/bsb_launcher.dart';
import 'package:scripturesongs/services/download_manager.dart';
import 'package:scripturesongs/services/lyrics_service.dart';
import 'package:scripturesongs/services/service_locator.dart';
import 'package:scripturesongs/services/wakelock_service.dart';
import 'package:scripturesongs/ui/home/home_manager.dart';
import 'package:scripturesongs/ui/player/synced_lyrics_view.dart';
import 'package:scripturesongs/ui/theme/app_theme.dart';
import 'package:scripturesongs/ui/theme/book_cover_theme.dart';
import 'package:scripturesongs/ui/widgets/ambient_backdrop.dart';
import 'package:scripturesongs/ui/widgets/book_cover_card.dart';

enum NowPlayingMode { lyrics, cover }

enum NowPlayingPresentation { modal, panel, theater }

class NowPlayingSheet {
  static Future<void> show(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final systemInsets = EdgeInsets.only(
      left: math.max(mediaQuery.padding.left, mediaQuery.viewPadding.left),
      right: math.max(mediaQuery.padding.right, mediaQuery.viewPadding.right),
      top: math.max(mediaQuery.padding.top, mediaQuery.viewPadding.top),
      bottom: math.max(
        mediaQuery.padding.bottom,
        mediaQuery.viewPadding.bottom,
      ),
    );
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: false,
      constraints: const BoxConstraints(maxWidth: double.infinity),
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => SizedBox(
        height: MediaQuery.sizeOf(sheetContext).height,
        child: NowPlayingView(
          presentation: NowPlayingPresentation.modal,
          systemInsets: systemInsets,
          onCollapse: () => Navigator.of(sheetContext).pop(),
        ),
      ),
    );
  }
}

class NowPlayingView extends StatefulWidget {
  final NowPlayingPresentation presentation;
  final VoidCallback? onCollapse;
  final VoidCallback? onToggleTheater;
  final Future<bool> Function(BibleReference reference)? onOpenInBsb;
  final EdgeInsets? systemInsets;

  const NowPlayingView({
    super.key,
    required this.presentation,
    this.onCollapse,
    this.onToggleTheater,
    this.onOpenInBsb,
    this.systemInsets,
  });

  @override
  State<NowPlayingView> createState() => _NowPlayingViewState();
}

class _NowPlayingViewState extends State<NowPlayingView>
    with WidgetsBindingObserver {
  final _homeManager = getIt<HomeManager>();
  final _audioManager = getIt<AudioManager>();
  final _downloadManager = getIt<DownloadManager>();
  final _lyricsService = getIt<LyricsService>();
  final _wakelockService = getIt<WakelockService>();

  NowPlayingMode _preferredMode = NowPlayingMode.lyrics;
  String? _loadedTrackId;
  SyncedLyrics? _lyrics;
  bool _loadingLyrics = false;
  AppLifecycleState? _lifecycleState;

  @override
  void initState() {
    super.initState();
    _lifecycleState = WidgetsBinding.instance.lifecycleState;
    WidgetsBinding.instance.addObserver(this);
    _audioManager.currentSongNotifier.addListener(_handleTrackChanged);
    _audioManager.playButtonNotifier.addListener(_syncWakelock);
    _loadLyricsForCurrent();
  }

  @override
  void didUpdateWidget(covariant NowPlayingView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.presentation != widget.presentation) {
      _syncWakelock();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycleState = state;
    _syncWakelock();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _audioManager.playButtonNotifier.removeListener(_syncWakelock);
    _audioManager.currentSongNotifier.removeListener(_handleTrackChanged);
    _wakelockService.release(this);
    super.dispose();
  }

  void _syncWakelock() {
    final isFullScreen =
        widget.presentation == NowPlayingPresentation.modal ||
        widget.presentation == NowPlayingPresentation.theater;
    final isForeground =
        _lifecycleState == null ||
        _lifecycleState == AppLifecycleState.resumed;
    final isPlaying =
        _audioManager.playButtonNotifier.value == ButtonState.playing;
    final mediaItem = _audioManager.currentSongNotifier.value;
    final activeLyrics =
        (mediaItem != null &&
            _lyrics != null &&
            _lyrics!.trackId == mediaItem.id)
        ? _lyrics
        : null;
    final showingLyrics =
        _preferredMode == NowPlayingMode.lyrics &&
        activeLyrics != null &&
        activeLyrics.lines.isNotEmpty;

    if (isFullScreen && isForeground && isPlaying && showingLyrics) {
      _wakelockService.acquire(this);
    } else {
      _wakelockService.release(this);
    }
  }

  void _handleTrackChanged() {
    final nextId = _audioManager.currentSongNotifier.value?.id;
    if (nextId != _loadedTrackId) {
      _loadLyricsForCurrent();
    } else {
      _syncWakelock();
    }
  }

  Future<void> _loadLyricsForCurrent() async {
    final mediaItem = _audioManager.currentSongNotifier.value;
    if (mediaItem == null) {
      if (mounted) {
        setState(() {
          _loadedTrackId = null;
          _lyrics = null;
          _loadingLyrics = false;
        });
      } else {
        _loadedTrackId = null;
        _lyrics = null;
        _loadingLyrics = false;
      }
      _syncWakelock();
      return;
    }

    final trackId = mediaItem.id;
    _loadedTrackId = trackId;
    if (mounted) {
      setState(() => _loadingLyrics = true);
    }
    _syncWakelock();

    final track = _homeManager.findTrackById(trackId);
    SyncedLyrics? loaded;
    if (track != null) {
      final version = await _downloadManager.getActiveVersion(track);
      loaded = await _lyricsService.getLyricsForVersion(version.id);
    }

    if (!mounted || _loadedTrackId != trackId) return;
    setState(() {
      _lyrics = loaded;
      _loadingLyrics = false;
    });
    _syncWakelock();
  }

  @override
  Widget build(BuildContext context) {
    final isModal = widget.presentation == NowPlayingPresentation.modal;
    final isTheater = widget.presentation == NowPlayingPresentation.theater;

    return ValueListenableBuilder<MediaItem?>(
      valueListenable: _audioManager.currentSongNotifier,
      builder: (context, mediaItem, _) {
        final track = mediaItem != null
            ? _homeManager.findTrackById(mediaItem.id)
            : null;
        final collection = track != null
            ? _homeManager.findCollectionForTrack(track.id)
            : _homeManager.playingCollectionNotifier.value;
        final palette = track != null
            ? _homeManager.paletteForTrack(track)
            : _homeManager.paletteForPlaying();

        if (mediaItem == null) {
          return _buildEmptyState(context, palette);
        }

        final activeLyrics =
            (_lyrics != null && _lyrics!.trackId == mediaItem.id)
            ? _lyrics
            : null;
        final hasLyrics = activeLyrics != null && activeLyrics.lines.isNotEmpty;
        final effectiveMode = hasLyrics
            ? _preferredMode
            : NowPlayingMode.cover;
        final bibleReference = track != null
            ? BibleReference.tryParse(track.reference)
            : null;

        const inkLight = Color(0xFFFAF5EC);
        final inkMuted = inkLight.withValues(alpha: 0.68);
        final useSystemInsets = isModal || isTheater;
        final mediaQuery = MediaQuery.of(context);
        final minimumInsets = useSystemInsets
            ? EdgeInsets.only(
                left: math.max(
                  mediaQuery.viewPadding.left,
                  widget.systemInsets?.left ?? 0.0,
                ),
                right: math.max(
                  mediaQuery.viewPadding.right,
                  widget.systemInsets?.right ?? 0.0,
                ),
                top:
                    math.max(
                      mediaQuery.viewPadding.top,
                      widget.systemInsets?.top ?? 0.0,
                    ) +
                    (isModal ? 10.0 : 0.0),
                bottom: math.max(
                  mediaQuery.viewPadding.bottom,
                  widget.systemInsets?.bottom ?? 0.0,
                ),
              )
            : EdgeInsets.zero;

        final content = AmbientBackdrop(
          palette: palette,
          immersive: true,
          child: SafeArea(
            top: useSystemInsets,
            bottom: useSystemInsets,
            minimum: minimumInsets,
            child: Stack(
              children: [
                Column(
                  children: [
                    if (isModal)
                      Padding(
                        padding: const EdgeInsets.only(top: 10, bottom: 2),
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: inkLight.withValues(alpha: 0.28),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    _buildHeader(
                      context,
                      mediaItem: mediaItem,
                      collection: collection,
                      inkLight: inkLight,
                      inkMuted: inkMuted,
                    ),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 350),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        layoutBuilder: (currentChild, previousChildren) {
                          final seenKeys = <Key>{};
                          if (currentChild?.key != null) {
                            seenKeys.add(currentChild!.key!);
                          }
                          final uniquePrevious = <Widget>[];
                          for (final child in previousChildren.reversed) {
                            final key = child.key;
                            if (key != null && !seenKeys.add(key)) {
                              continue;
                            }
                            uniquePrevious.add(child);
                          }
                          return Stack(
                            alignment: Alignment.center,
                            children: [
                              ...uniquePrevious.reversed,
                              if (currentChild != null) currentChild,
                            ],
                          );
                        },
                        child:
                            effectiveMode == NowPlayingMode.lyrics &&
                                activeLyrics != null
                            ? SyncedLyricsView(
                                key: ValueKey(
                                  'lyrics_${activeLyrics.versionId}',
                                ),
                                lyrics: activeLyrics,
                                progressListenable:
                                    _homeManager.progressNotifier,
                                onSeek: _audioManager.seek,
                                fontSize: isTheater ? 34 : (isModal ? 24 : 25),
                                horizontalPadding: EdgeInsets.symmetric(
                                  horizontal: isTheater ? 64 : 26,
                                ),
                                activeColor: inkLight,
                                accentColor: palette.foil,
                              )
                            : _buildCoverStage(
                                context,
                                mediaItem: mediaItem,
                                collection: collection,
                                palette: palette,
                                inkLight: inkLight,
                                inkMuted: inkMuted,
                                isLoadingLyrics: _loadingLyrics,
                              ),
                      ),
                    ),
                    _buildTransportDock(
                      context,
                      track: track,
                      palette: palette,
                      inkLight: inkLight,
                      inkMuted: inkMuted,
                      maxWidth: isTheater ? 680 : double.infinity,
                    ),
                  ],
                ),
                Positioned(
                  top: isModal ? 22 : 12,
                  right: isTheater ? 20 : 8,
                  child: _buildActionRail(
                    context,
                    track: track,
                    bibleReference: bibleReference,
                    palette: palette,
                    hasLyrics: hasLyrics,
                    effectiveMode: effectiveMode,
                    inkLight: inkLight,
                    inkMuted: inkMuted,
                  ),
                ),
              ],
            ),
          ),
        );

        if (!useSystemInsets) return content;

        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.light,
            statusBarBrightness: Brightness.dark,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarIconBrightness: Brightness.light,
          ),
          child: content,
        );
      },
    );
  }

  Widget _buildHeader(
    BuildContext context, {
    required MediaItem mediaItem,
    required Collection? collection,
    required Color inkLight,
    required Color inkMuted,
  }) {
    final isTheater = widget.presentation == NowPlayingPresentation.theater;
    final isModal = widget.presentation == NowPlayingPresentation.modal;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        isTheater ? 20 : 8,
        isModal ? 6 : 12,
        (isTheater ? 20 : 8) + 44,
        8,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (isModal && widget.onCollapse != null)
            IconButton(
              icon: Icon(Icons.keyboard_arrow_down_rounded, color: inkLight),
              iconSize: 28,
              visualDensity: VisualDensity.compact,
              tooltip: 'Minimize player',
              onPressed: widget.onCollapse,
            )
          else if (widget.onToggleTheater != null)
            IconButton(
              icon: Icon(
                isTheater
                    ? Icons.close_fullscreen_rounded
                    : Icons.open_in_full_rounded,
                color: inkLight,
              ),
              iconSize: 20,
              visualDensity: VisualDensity.compact,
              tooltip: isTheater ? 'Exit theater mode (Esc)' : 'Theater mode',
              onPressed: widget.onToggleTheater,
            ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  mediaItem.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppTheme.bodyFont,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    height: 1.18,
                    color: inkLight,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  mediaItem.artist ?? collection?.title ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppTheme.bodyFont,
                    fontSize: 12,
                    color: inkMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionRail(
    BuildContext context, {
    required Track? track,
    required BibleReference? bibleReference,
    required BookCoverPalette palette,
    required bool hasLyrics,
    required NowPlayingMode effectiveMode,
    required Color inkLight,
    required Color inkMuted,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: Icon(
            effectiveMode == NowPlayingMode.lyrics
                ? Icons.lyrics_rounded
                : Icons.lyrics_outlined,
            size: 21,
            color: !hasLyrics
                ? inkLight.withValues(alpha: 0.28)
                : (effectiveMode == NowPlayingMode.lyrics
                      ? palette.foil
                      : inkMuted),
          ),
          visualDensity: VisualDensity.compact,
          tooltip: !hasLyrics
              ? 'Synced lyrics coming soon'
              : (effectiveMode == NowPlayingMode.lyrics
                    ? 'Show book cover'
                    : 'Show synced lyrics'),
          onPressed: hasLyrics
              ? () {
                  setState(() {
                    _preferredMode = effectiveMode == NowPlayingMode.lyrics
                        ? NowPlayingMode.cover
                        : NowPlayingMode.lyrics;
                  });
                  _syncWakelock();
                }
              : null,
        ),
        if (track != null)
          ValueListenableBuilder<List<Track>>(
            valueListenable: _homeManager.favoritesNotifier,
            builder: (_, _, _) {
              final isFav = _homeManager.isFavorite(track);
              return IconButton(
                icon: Icon(
                  isFav
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: isFav ? palette.foil : inkMuted,
                  size: 21,
                ),
                visualDensity: VisualDensity.compact,
                tooltip: isFav ? 'Remove favorite' : 'Add favorite',
                onPressed: () => _homeManager.toggleFavorite(track),
              );
            },
          ),
        if (bibleReference != null)
          IconButton(
            icon: Icon(Icons.menu_book_rounded, color: inkMuted, size: 21),
            visualDensity: VisualDensity.compact,
            tooltip: 'Open in BSB',
            onPressed: () => _openInBsb(context, bibleReference),
          ),
      ],
    );
  }

  Future<void> _openInBsb(
    BuildContext context,
    BibleReference reference,
  ) async {
    final launched =
        await (widget.onOpenInBsb ?? BsbLauncher.launchReference)(reference);
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open passage in BSB.')),
      );
    }
  }

  Widget _buildCoverStage(
    BuildContext context, {
    required MediaItem mediaItem,
    required Collection? collection,
    required BookCoverPalette palette,
    required Color inkLight,
    required Color inkMuted,
    required bool isLoadingLyrics,
  }) {
    final isTheater = widget.presentation == NowPlayingPresentation.theater;
    final coverWidth = isTheater ? 260.0 : 210.0;

    return Center(
      key: ValueKey('cover_${mediaItem.id}'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            BookCoverCard(
              title: collection?.title ?? 'Scripture Songs',
              subtitle: collection?.subtitle,
              eyebrow: collection != null
                  ? '${collection.tracks.length} songs'
                  : null,
              palette: palette,
              size: BookCoverSize.hero,
              width: coverWidth,
              height: coverWidth * 1.25,
            ),
            const SizedBox(height: 28),
            Text(
              mediaItem.title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: AppTheme.displayFont,
                fontSize: isTheater ? 32 : 26,
                fontWeight: FontWeight.w500,
                letterSpacing: -0.4,
                color: inkLight,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: palette.foil.withValues(alpha: 0.3),
                ),
              ),
              child: Text(
                mediaItem.artist ?? '',
                style: TextStyle(
                  fontFamily: AppTheme.bodyFont,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.4,
                  color: palette.foil,
                ),
              ),
            ),
            if (isLoadingLyrics) ...[
              const SizedBox(height: 14),
              SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 1.8,
                  color: inkMuted,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTransportDock(
    BuildContext context, {
    required Track? track,
    required BookCoverPalette palette,
    required Color inkLight,
    required Color inkMuted,
    required double maxWidth,
  }) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ValueListenableBuilder<ProgressBarState>(
                valueListenable: _homeManager.progressNotifier,
                builder: (context, state, _) {
                  return ProgressBar(
                    progress: state.current,
                    buffered: state.buffered,
                    total: state.total,
                    onSeek: _audioManager.seek,
                    barHeight: 4,
                    thumbRadius: 6,
                    thumbGlowRadius: 14,
                    baseBarColor: inkLight.withValues(alpha: 0.16),
                    bufferedBarColor: inkLight.withValues(alpha: 0.24),
                    progressBarColor: palette.foil,
                    thumbColor: inkLight,
                    timeLabelTextStyle: TextStyle(
                      fontFamily: AppTheme.bodyFont,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: inkMuted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  );
                },
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  ValueListenableBuilder<LoopMode>(
                    valueListenable: _audioManager.loopModeNotifier,
                    builder: (context, loopMode, _) {
                      final icon = loopMode == LoopMode.one
                          ? Icons.repeat_one_rounded
                          : Icons.repeat_rounded;
                      return IconButton(
                        icon: Icon(icon),
                        color: loopMode == LoopMode.off
                            ? inkMuted.withValues(alpha: 0.7)
                            : palette.foil,
                        tooltip: 'Repeat mode',
                        onPressed: _audioManager.cycleLoopMode,
                      );
                    },
                  ),
                  IconButton(
                    onPressed: _homeManager.playPrevious,
                    icon: Icon(Icons.skip_previous_rounded, color: inkLight),
                    iconSize: 34,
                    tooltip: 'Previous track',
                  ),
                  ValueListenableBuilder<ButtonState>(
                    valueListenable: _audioManager.playButtonNotifier,
                    builder: (_, state, _) {
                      final isLoading = state == ButtonState.loading;
                      final isPlaying = state == ButtonState.playing;
                      return SizedBox(
                        width: 64,
                        height: 64,
                        child: Material(
                          color: inkLight,
                          shape: const CircleBorder(),
                          elevation: 4,
                          shadowColor: Colors.black.withValues(alpha: 0.35),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: isLoading
                                ? null
                                : (isPlaying
                                      ? _audioManager.pause
                                      : _audioManager.play),
                            child: Center(
                              child: isLoading
                                  ? SizedBox(
                                      width: 24,
                                      height: 24,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.5,
                                        color: palette.secondary,
                                      ),
                                    )
                                  : Icon(
                                      isPlaying
                                          ? Icons.pause_rounded
                                          : Icons.play_arrow_rounded,
                                      size: 36,
                                      color: palette.secondary,
                                    ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  IconButton(
                    onPressed: _homeManager.playNext,
                    icon: Icon(Icons.skip_next_rounded, color: inkLight),
                    iconSize: 34,
                    tooltip: 'Next track',
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.ios_share_rounded,
                      color: track != null
                          ? inkMuted
                          : inkMuted.withValues(alpha: 0.35),
                      size: 20,
                    ),
                    tooltip: 'Share track',
                    onPressed: track != null
                        ? _homeManager.shareCurrentTrack
                        : null,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, BookCoverPalette palette) {
    final colors = EditorialColors.of(context);
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(left: BorderSide(color: colors.borderSubtle)),
      ),
      padding: const EdgeInsets.all(32),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Opacity(
              opacity: 0.88,
              child: BookCoverCard(
                title: 'Scripture\nSongs',
                subtitle: 'Ready to listen',
                palette: palette,
                size: BookCoverSize.card,
                width: 156,
                height: 195,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Select a song to listen',
              style: Theme.of(context).textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Synced lyrics will glide here as Scripture plays.',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: colors.inkSecondary),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
