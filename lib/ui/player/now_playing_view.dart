import 'package:audio_video_progress_bar/audio_video_progress_bar.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:material_ui/material_ui.dart';
import 'package:scripturesongs/models/catalog_models.dart';
import 'package:scripturesongs/models/lyrics_models.dart';
import 'package:scripturesongs/services/audio_manager.dart';
import 'package:scripturesongs/services/download_manager.dart';
import 'package:scripturesongs/services/lyrics_service.dart';
import 'package:scripturesongs/services/service_locator.dart';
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
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: false,
      backgroundColor: Colors.transparent,
      builder: (context) => SizedBox(
        height: MediaQuery.sizeOf(context).height,
        child: NowPlayingView(
          presentation: NowPlayingPresentation.modal,
          onCollapse: () => Navigator.of(context).pop(),
        ),
      ),
    );
  }
}

class NowPlayingView extends StatefulWidget {
  final NowPlayingPresentation presentation;
  final VoidCallback? onCollapse;
  final VoidCallback? onToggleTheater;

  const NowPlayingView({
    super.key,
    required this.presentation,
    this.onCollapse,
    this.onToggleTheater,
  });

  @override
  State<NowPlayingView> createState() => _NowPlayingViewState();
}

class _NowPlayingViewState extends State<NowPlayingView> {
  final _homeManager = getIt<HomeManager>();
  final _audioManager = getIt<AudioManager>();
  final _downloadManager = getIt<DownloadManager>();
  final _lyricsService = getIt<LyricsService>();

  NowPlayingMode _preferredMode = NowPlayingMode.lyrics;
  String? _loadedTrackId;
  SyncedLyrics? _lyrics;
  bool _loadingLyrics = false;

  @override
  void initState() {
    super.initState();
    _audioManager.currentSongNotifier.addListener(_handleTrackChanged);
    _loadLyricsForCurrent();
  }

  @override
  void dispose() {
    _audioManager.currentSongNotifier.removeListener(_handleTrackChanged);
    super.dispose();
  }

  void _handleTrackChanged() {
    final nextId = _audioManager.currentSongNotifier.value?.id;
    if (nextId != _loadedTrackId) {
      _loadLyricsForCurrent();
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
      }
      return;
    }

    final trackId = mediaItem.id;
    _loadedTrackId = trackId;
    if (mounted) {
      setState(() => _loadingLyrics = true);
    }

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

        const inkLight = Color(0xFFFAF5EC);
        final inkMuted = inkLight.withValues(alpha: 0.68);

        return AmbientBackdrop(
          palette: palette,
          immersive: true,
          child: SafeArea(
            top: isModal || isTheater,
            bottom: isModal || isTheater,
            child: Column(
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
                  track: track,
                  collection: collection,
                  palette: palette,
                  hasLyrics: hasLyrics,
                  effectiveMode: effectiveMode,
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
                            key: ValueKey('lyrics_${activeLyrics.versionId}'),
                            lyrics: activeLyrics,
                            progressListenable: _homeManager.progressNotifier,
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
          ),
        );
      },
    );
  }

  Widget _buildHeader(
    BuildContext context, {
    required MediaItem mediaItem,
    required Track? track,
    required Collection? collection,
    required BookCoverPalette palette,
    required bool hasLyrics,
    required NowPlayingMode effectiveMode,
    required Color inkLight,
    required Color inkMuted,
  }) {
    final isTheater = widget.presentation == NowPlayingPresentation.theater;
    final isModal = widget.presentation == NowPlayingPresentation.modal;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        isTheater ? 24 : 12,
        isModal ? 6 : 14,
        isTheater ? 24 : 12,
        8,
      ),
      child: Row(
        children: [
          if (isModal && widget.onCollapse != null)
            IconButton(
              icon: Icon(Icons.keyboard_arrow_down_rounded, color: inkLight),
              iconSize: 28,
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
              tooltip: isTheater ? 'Exit theater mode (Esc)' : 'Theater mode',
              onPressed: widget.onToggleTheater,
            ),
          const SizedBox(width: 4),
          BookCoverCard(
            title: collection?.title ?? 'Scripture',
            palette: palette,
            size: BookCoverSize.micro,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  mediaItem.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppTheme.bodyFont,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: inkLight,
                  ),
                ),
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
          const SizedBox(width: 8),
          _ModeToggleButton(
            mode: effectiveMode,
            lyricsAvailable: hasLyrics,
            inkLight: inkLight,
            foil: palette.foil,
            onChanged: (mode) => setState(() => _preferredMode = mode),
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
                  tooltip: isFav ? 'Remove favorite' : 'Add favorite',
                  onPressed: () => _homeManager.toggleFavorite(track),
                );
              },
            ),
        ],
      ),
    );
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

class _ModeToggleButton extends StatelessWidget {
  final NowPlayingMode mode;
  final bool lyricsAvailable;
  final Color inkLight;
  final Color foil;
  final ValueChanged<NowPlayingMode> onChanged;

  const _ModeToggleButton({
    required this.mode,
    required this.lyricsAvailable,
    required this.inkLight,
    required this.foil,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: inkLight.withValues(alpha: 0.14)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Tooltip(
            message: lyricsAvailable
                ? 'Synced lyrics'
                : 'Synced lyrics coming soon',
            child: _SegmentIcon(
              icon: Icons.subject_rounded,
              selected: mode == NowPlayingMode.lyrics,
              enabled: lyricsAvailable,
              inkLight: inkLight,
              foil: foil,
              onTap: lyricsAvailable
                  ? () => onChanged(NowPlayingMode.lyrics)
                  : null,
            ),
          ),
          Tooltip(
            message: 'Book cover',
            child: _SegmentIcon(
              icon: Icons.auto_stories_rounded,
              selected: mode == NowPlayingMode.cover,
              enabled: true,
              inkLight: inkLight,
              foil: foil,
              onTap: () => onChanged(NowPlayingMode.cover),
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentIcon extends StatelessWidget {
  final IconData icon;
  final bool selected;
  final bool enabled;
  final Color inkLight;
  final Color foil;
  final VoidCallback? onTap;

  const _SegmentIcon({
    required this.icon,
    required this.selected,
    required this.enabled,
    required this.inkLight,
    required this.foil,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: selected
              ? inkLight.withValues(alpha: 0.18)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Icon(
          icon,
          size: 16,
          color: !enabled
              ? inkLight.withValues(alpha: 0.28)
              : (selected ? foil : inkLight.withValues(alpha: 0.65)),
        ),
      ),
    );
  }
}
