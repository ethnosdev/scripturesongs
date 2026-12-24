import 'package:just_audio_background/just_audio_background.dart';
import 'package:material_ui/material_ui.dart';
import 'package:scripturesongs/models/catalog_models.dart';
import 'package:scripturesongs/services/audio_manager.dart';
import 'package:scripturesongs/services/download_manager.dart';
import 'package:scripturesongs/services/service_locator.dart';
import 'package:scripturesongs/ui/home/home_manager.dart';
import 'package:scripturesongs/ui/player/mini_player_bar.dart';
import 'package:scripturesongs/ui/theme/app_theme.dart';
import 'package:scripturesongs/ui/theme/book_cover_theme.dart';
import 'package:scripturesongs/ui/widgets/book_cover_card.dart';

class AlbumDetailScreen extends StatelessWidget {
  final String collectionId;
  final VoidCallback? onBack;
  final bool showBackButton;
  final bool hasFloatingMiniPlayer;
  final double bottomPadding;

  const AlbumDetailScreen({
    super.key,
    required this.collectionId,
    this.onBack,
    this.showBackButton = true,
    this.hasFloatingMiniPlayer = true,
    this.bottomPadding = MiniPlayerBar.defaultBottomPadding,
  });

  @override
  Widget build(BuildContext context) {
    final homeManager = getIt<HomeManager>();
    final downloadManager = getIt<DownloadManager>();
    final audioManager = getIt<AudioManager>();
    final colors = EditorialColors.of(context);
    final isFavorites = collectionId == BookCoverTheme.favoritesCollectionId;

    return ValueListenableBuilder<List<Track>>(
      valueListenable: homeManager.favoritesNotifier,
      builder: (context, favorites, _) {
        final collection = isFavorites
            ? null
            : homeManager.findCollectionById(collectionId);
        final tracks = isFavorites ? favorites : (collection?.tracks ?? const []);
        final title = isFavorites
            ? 'Favorites'
            : (collection?.title ?? 'Collection');
        final subtitle = isFavorites
            ? 'Saved scripture songs'
            : collection?.subtitle;
        final palette = isFavorites
            ? BookCoverTheme.favoritesPalette
            : (collection != null
                  ? BookCoverTheme.forCollection(collection)
                  : BookCoverTheme.forCollectionId(collectionId));

        return ValueListenableBuilder<Map<String, TrackStatus>>(
          valueListenable: downloadManager.trackStatuses,
          builder: (context, statuses, _) {
            final downloaded = homeManager.downloadedCount(tracks, statuses);
            final allDownloaded = tracks.isNotEmpty && downloaded == tracks.length;
            final anyDownloading = tracks.any(
              (t) => statuses[t.id] == TrackStatus.downloading,
            );

            return CustomScrollView(
              slivers: [
                SliverAppBar(
                  pinned: true,
                  backgroundColor: colors.background,
                  leading: showBackButton
                      ? IconButton(
                          icon: Icon(
                            Icons.arrow_back_rounded,
                            color: colors.inkPrimary,
                          ),
                          onPressed:
                              onBack ?? () => Navigator.of(context).maybePop(),
                        )
                      : null,
                  automaticallyImplyLeading: showBackButton,
                  title: Text(
                    title,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontFamily: AppTheme.displayFont,
                    ),
                  ),
                ),

                // Editorial Hero Header
                SliverToBoxAdapter(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          palette.primary.withValues(
                            alpha:
                                Theme.of(context).brightness == Brightness.dark
                                ? 0.22
                                : 0.1,
                          ),
                          colors.background,
                        ],
                      ),
                    ),
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                    child: SafeArea(
                      top: false,
                      bottom: false,
                      child: LayoutBuilder(
                      builder: (context, constraints) {
                        final isWide = constraints.maxWidth >= 520;
                        final cover = BookCoverCard(
                          title: title,
                          subtitle: subtitle,
                          eyebrow:
                              '${tracks.length} ${tracks.length == 1 ? 'song' : 'songs'}',
                          palette: palette,
                          size: BookCoverSize.hero,
                          width: isWide ? 168 : 156,
                          height: isWide ? 210 : 195,
                        );

                        final info = Column(
                          crossAxisAlignment: isWide
                              ? CrossAxisAlignment.start
                              : CrossAxisAlignment.center,
                          children: [
                            Text(
                              title,
                              textAlign: isWide
                                  ? TextAlign.start
                                  : TextAlign.center,
                              style: Theme.of(
                                context,
                              ).textTheme.displayMedium,
                            ),
                            if (subtitle != null && subtitle.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                subtitle,
                                textAlign: isWide
                                    ? TextAlign.start
                                    : TextAlign.center,
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(color: colors.inkSecondary),
                              ),
                            ],
                            const SizedBox(height: 8),
                            Text(
                              tracks.isEmpty
                                  ? 'No songs yet'
                                  : '${tracks.length} ${tracks.length == 1 ? 'track' : 'tracks'} · $downloaded offline',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: colors.inkTertiary),
                            ),
                            const SizedBox(height: 18),
                            _buildActionRow(
                              context,
                              homeManager: homeManager,
                              collection: collection,
                              isFavorites: isFavorites,
                              tracks: tracks,
                              downloaded: downloaded,
                              allDownloaded: allDownloaded,
                              anyDownloading: anyDownloading,
                              palette: palette,
                            ),
                          ],
                        );

                        if (isWide) {
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              cover,
                              const SizedBox(width: 28),
                              Expanded(child: info),
                            ],
                          );
                        }
                        return Column(
                          children: [cover, const SizedBox(height: 20), info],
                        );
                      },
                    ),
                    ),
                  ),
                ),

                if (tracks.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isFavorites
                                  ? Icons.favorite_border_rounded
                                  : Icons.library_music_outlined,
                              size: 44,
                              color: colors.inkTertiary,
                            ),
                            const SizedBox(height: 14),
                            Text(
                              isFavorites
                                  ? 'No favorite songs yet'
                                  : 'No tracks in this collection',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            if (isFavorites) ...[
                              const SizedBox(height: 6),
                              Text(
                                'Tap the heart next to any song to keep it close.',
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  )
                else
                  ValueListenableBuilder<MediaItem?>(
                    valueListenable: audioManager.currentSongNotifier,
                    builder: (context, currentMedia, _) {
                      final resolvedBottom = MiniPlayerBar.scrollBottomPadding(
                        context,
                        hasTrack: hasFloatingMiniPlayer && currentMedia != null,
                        basePadding: bottomPadding,
                      );
                      return SliverSafeArea(
                        top: false,
                        bottom: false,
                        sliver: SliverPadding(
                          padding: EdgeInsets.fromLTRB(
                            12,
                            4,
                            12,
                            resolvedBottom,
                          ),
                          sliver: SliverList.separated(
                            itemCount: tracks.length,
                            separatorBuilder: (_, _) => Divider(
                              indent: 58,
                              endIndent: 16,
                              color: colors.borderSubtle.withValues(alpha: 0.65),
                            ),
                            itemBuilder: (context, index) {
                              return _AlbumTrackRow(
                                track: tracks[index],
                                index: index,
                                collectionId: collectionId,
                                palette: palette,
                              );
                            },
                          ),
                        ),
                      );
                    },
                  ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildActionRow(
    BuildContext context, {
    required HomeManager homeManager,
    required Collection? collection,
    required bool isFavorites,
    required List<Track> tracks,
    required int downloaded,
    required bool allDownloaded,
    required bool anyDownloading,
    required BookCoverPalette palette,
  }) {
    final colors = EditorialColors.of(context);
    if (tracks.isEmpty) return const SizedBox.shrink();

    if (allDownloaded) {
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          FilledButton.icon(
            onPressed: () => homeManager.playCollection(collectionId),
            icon: const Icon(Icons.play_arrow_rounded, size: 20),
            label: const Text('Play Album'),
            style: FilledButton.styleFrom(
              backgroundColor: palette.primary,
              foregroundColor: const Color(0xFFFAF5EC),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: colors.success.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: colors.success.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.offline_pin_rounded, size: 15, color: colors.success),
                const SizedBox(width: 5),
                Text(
                  'Offline Ready',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: colors.success,
                    letterSpacing: 0.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final downloadLabel = anyDownloading
        ? 'Downloading $downloaded of ${tracks.length}…'
        : (isFavorites ? 'Download All' : 'Download Album');

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      alignment: WrapAlignment.center,
      children: [
        FilledButton.icon(
          onPressed: anyDownloading
              ? null
              : () {
                  if (isFavorites) {
                    homeManager.downloadFavorites();
                  } else if (collection != null) {
                    homeManager.downloadCollection(collection);
                  }
                },
          icon: anyDownloading
              ? const SizedBox(
                  width: 15,
                  height: 15,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.download_rounded, size: 18),
          label: Text(downloadLabel),
          style: FilledButton.styleFrom(
            backgroundColor: palette.primary,
            foregroundColor: const Color(0xFFFAF5EC),
          ),
        ),
        if (downloaded > 0)
          OutlinedButton.icon(
            onPressed: () => homeManager.playCollection(collectionId),
            icon: const Icon(Icons.play_arrow_rounded, size: 18),
            label: const Text('Play'),
          ),
      ],
    );
  }
}

class _AlbumTrackRow extends StatelessWidget {
  final Track track;
  final int index;
  final String collectionId;
  final BookCoverPalette palette;

  const _AlbumTrackRow({
    required this.track,
    required this.index,
    required this.collectionId,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final homeManager = getIt<HomeManager>();
    final audioManager = getIt<AudioManager>();
    final downloadManager = getIt<DownloadManager>();
    final colors = EditorialColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeAccent = isDark ? palette.foil : palette.primary;

    return ValueListenableBuilder<MediaItem?>(
      valueListenable: audioManager.currentSongNotifier,
      builder: (context, currentMedia, _) {
        final isActive = currentMedia?.id == track.id;

        return Material(
          color: isActive
              ? activeAccent.withValues(alpha: isDark ? 0.14 : 0.08)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => homeManager.playTrack(
              track,
              collectionId: collectionId,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 70),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(
                  children: [
                    SizedBox(
                      width: 34,
                      child: Center(
                        child: isActive
                            ? ValueListenableBuilder<ButtonState>(
                                valueListenable:
                                    audioManager.playButtonNotifier,
                                builder: (_, btnState, _) {
                                  return _PlayingIndicator(
                                    color: activeAccent,
                                    isPlaying:
                                        btnState == ButtonState.playing,
                                  );
                                },
                              )
                            : Text(
                                '${index + 1}',
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(
                                      color: colors.inkTertiary,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                                  color: isActive
                                      ? activeAccent
                                      : colors.inkPrimary,
                                  fontWeight: isActive
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            track.reference,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: colors.inkSecondary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    // Download status icon / progress ring
                    ValueListenableBuilder<Map<String, TrackStatus>>(
                      valueListenable: downloadManager.trackStatuses,
                      builder: (_, statuses, _) {
                        final status =
                            statuses[track.id] ?? TrackStatus.notDownloaded;
                        if (status == TrackStatus.downloading) {
                          return ValueListenableBuilder<Map<String, double>>(
                            valueListenable: downloadManager.trackProgresses,
                            builder: (_, progresses, _) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                child: SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    value: progresses[track.id] ?? 0.0,
                                    strokeWidth: 2.5,
                                    color: activeAccent,
                                  ),
                                ),
                              );
                            },
                          );
                        }
                        if (status == TrackStatus.notDownloaded) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Icon(
                              Icons.cloud_download_outlined,
                              size: 19,
                              color: colors.inkTertiary,
                            ),
                          );
                        }
                        return const SizedBox.shrink();
                      },
                    ),
                    // Favorite toggle
                    ValueListenableBuilder<List<Track>>(
                      valueListenable: homeManager.favoritesNotifier,
                      builder: (_, _, _) {
                        final isFav = homeManager.isFavorite(track);
                        return IconButton(
                          icon: Icon(
                            isFav
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            size: 20,
                            color: isFav ? activeAccent : colors.inkTertiary,
                          ),
                          tooltip: isFav ? 'Remove favorite' : 'Add favorite',
                          onPressed: () => homeManager.toggleFavorite(track),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PlayingIndicator extends StatefulWidget {
  final Color color;
  final bool isPlaying;

  const _PlayingIndicator({required this.color, required this.isPlaying});

  @override
  State<_PlayingIndicator> createState() => _PlayingIndicatorState();
}

class _PlayingIndicatorState extends State<_PlayingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    if (widget.isPlaying) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant _PlayingIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.isPlaying && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, _) {
        final t = widget.isPlaying ? _controller.value : 0.35;
        final heights = [
          6.0 + 10.0 * t,
          14.0 - 8.0 * t,
          8.0 + 8.0 * ((t + 0.5) % 1.0),
        ];
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: List.generate(
            3,
            (i) => Container(
              width: 3,
              height: heights[i].clamp(4.0, 16.0),
              margin: const EdgeInsets.symmetric(horizontal: 1.2),
              decoration: BoxDecoration(
                color: widget.color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        );
      },
    );
  }
}
