import 'dart:math' as math;

import 'package:just_audio_background/just_audio_background.dart';
import 'package:material_ui/material_ui.dart';
import 'package:scripturesongs/services/audio_manager.dart';
import 'package:scripturesongs/services/service_locator.dart';
import 'package:scripturesongs/ui/home/home_manager.dart';
import 'package:scripturesongs/ui/player/now_playing_view.dart';
import 'package:scripturesongs/ui/theme/app_theme.dart';
import 'package:scripturesongs/ui/widgets/book_cover_card.dart';

class MiniPlayerBar extends StatelessWidget {
  final VoidCallback? onTap;

  static const double defaultBottomPadding = 36;
  static const double defaultBreathingRoom = 24;

  const MiniPlayerBar({super.key, this.onTap});

  /// Estimated rendered height of the floating miniplayer bar itself,
  /// excluding the bottom system safe-area inset.
  static double estimatedHeight(BuildContext context) {
    final textScaler = MediaQuery.textScalerOf(context);
    final titleHeight = textScaler.scale(14) * 1.45;
    final subtitleHeight = textScaler.scale(11.5) * 1.35;
    final rowContentHeight = math.max(48.0, titleHeight + subtitleHeight);
    // outer padding (4 + 10) + border (1 + 1) + inner padding (8 + 8)
    // + row content + progress bar (2.5)
    return 14.0 + 2.0 + 16.0 + rowContentHeight + 2.5;
  }

  /// Bottom scroll clearance for content sitting underneath [MiniPlayerBar].
  static double scrollBottomPadding(
    BuildContext context, {
    required bool hasTrack,
    double basePadding = defaultBottomPadding,
    double breathingRoom = defaultBreathingRoom,
  }) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    if (!hasTrack) {
      return safeBottom + basePadding;
    }
    return safeBottom + estimatedHeight(context) + breathingRoom;
  }

  @override
  Widget build(BuildContext context) {
    final audioManager = getIt<AudioManager>();
    final homeManager = getIt<HomeManager>();
    final colors = EditorialColors.of(context);

    return ValueListenableBuilder<MediaItem?>(
      valueListenable: audioManager.currentSongNotifier,
      builder: (context, item, _) {
        if (item == null) return const SizedBox.shrink();

        final track = homeManager.findTrackById(item.id);
        final collection = track != null
            ? homeManager.findCollectionForTrack(track.id)
            : homeManager.playingCollectionNotifier.value;
        final palette = homeManager.paletteForTrack(track);

        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
            child: GestureDetector(
              onVerticalDragEnd: (details) {
                if ((details.primaryVelocity ?? 0) < -180) {
                  (onTap ?? () => NowPlayingSheet.show(context))();
                }
              },
              child: Material(
                color: colors.surfaceElevated,
                elevation: 0,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: onTap ?? () => NowPlayingSheet.show(context),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: colors.borderSubtle),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.14),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(15),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
                            child: Row(
                              children: [
                                BookCoverCard(
                                  title: collection?.title ?? 'Scripture',
                                  palette: palette,
                                  size: BookCoverSize.micro,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        item.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleSmall
                                            ?.copyWith(
                                              color: colors.inkPrimary,
                                              fontSize: 14,
                                            ),
                                      ),
                                      Text(
                                        item.artist ?? collection?.title ?? '',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: colors.inkSecondary,
                                              fontSize: 11.5,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                                ValueListenableBuilder<ButtonState>(
                                  valueListenable:
                                      audioManager.playButtonNotifier,
                                  builder: (_, state, _) {
                                    if (state == ButtonState.loading) {
                                      return const Padding(
                                        padding: EdgeInsets.all(10),
                                        child: SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        ),
                                      );
                                    }
                                    final isPlaying =
                                        state == ButtonState.playing;
                                    return IconButton(
                                      icon: Icon(
                                        isPlaying
                                            ? Icons.pause_rounded
                                            : Icons.play_arrow_rounded,
                                        color: colors.inkPrimary,
                                        size: 28,
                                      ),
                                      onPressed: isPlaying
                                          ? audioManager.pause
                                          : audioManager.play,
                                    );
                                  },
                                ),
                                IconButton(
                                  icon: Icon(
                                    Icons.skip_next_rounded,
                                    color: colors.inkSecondary,
                                    size: 24,
                                  ),
                                  onPressed: homeManager.playNext,
                                ),
                              ],
                            ),
                          ),
                          // 2px hairline progress indicator along the bottom edge
                          ValueListenableBuilder<ProgressBarState>(
                            valueListenable: homeManager.progressNotifier,
                            builder: (_, progress, _) {
                              final totalMs = progress.total.inMilliseconds;
                              final ratio = totalMs > 0
                                  ? (progress.current.inMilliseconds / totalMs)
                                        .clamp(0.0, 1.0)
                                  : 0.0;
                              return SizedBox(
                                height: 2.5,
                                child: LinearProgressIndicator(
                                  value: ratio,
                                  backgroundColor: colors.borderSubtle
                                      .withValues(alpha: 0.45),
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    palette.primary,
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
