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

class AlbumsHomeScreen extends StatelessWidget {
  final ValueChanged<String> onOpenCollection;
  final VoidCallback? onOpenDownloads;
  final VoidCallback? onOpenSettings;
  final bool showTopActions;
  final bool hasFloatingMiniPlayer;
  final double bottomPadding;

  const AlbumsHomeScreen({
    super.key,
    required this.onOpenCollection,
    this.onOpenDownloads,
    this.onOpenSettings,
    this.showTopActions = true,
    this.hasFloatingMiniPlayer = true,
    this.bottomPadding = MiniPlayerBar.defaultBottomPadding,
  });

  @override
  Widget build(BuildContext context) {
    final homeManager = getIt<HomeManager>();
    final downloadManager = getIt<DownloadManager>();
    final audioManager = getIt<AudioManager>();
    final colors = EditorialColors.of(context);

    return CustomScrollView(
      slivers: [
        if (showTopActions)
          SliverAppBar(
            floating: true,
            pinned: true,
            backgroundColor: colors.background,
            titleSpacing: 20,
            title: Text(
              'Scripture Songs',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontFamily: AppTheme.displayFont,
                fontWeight: FontWeight.w600,
              ),
            ),
            actions: [
              if (onOpenDownloads != null)
                ValueListenableBuilder<Map<String, TrackStatus>>(
                  valueListenable: downloadManager.trackStatuses,
                  builder: (_, statuses, _) {
                    final isDownloading = statuses.values.any(
                      (s) => s == TrackStatus.downloading,
                    );
                    return IconButton(
                      tooltip: 'Downloads',
                      onPressed: onOpenDownloads,
                      icon: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Icon(
                            Icons.download_for_offline_outlined,
                            color: colors.inkPrimary,
                          ),
                          if (isDownloading)
                            Positioned(
                              right: -1,
                              top: -1,
                              child: Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: colors.brandAccent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              if (onOpenSettings != null)
                IconButton(
                  tooltip: 'Settings',
                  onPressed: onOpenSettings,
                  icon: Icon(Icons.settings_outlined, color: colors.inkPrimary),
                ),
              const SizedBox(width: 8),
            ],
          )
        else
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 28, 28, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'LIBRARY',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      letterSpacing: 1.4,
                      color: colors.inkTertiary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Scripture Songs',
                    style: Theme.of(context).textTheme.displayMedium,
                  ),
                ],
              ),
            ),
          ),

        // Pinned Favorites shortcut card
        SliverSafeArea(
          top: false,
          bottom: false,
          sliver: SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                showTopActions ? 20 : 28,
                14,
                showTopActions ? 20 : 28,
                22,
              ),
              child: ValueListenableBuilder<List<Track>>(
                valueListenable: homeManager.favoritesNotifier,
                builder: (context, favs, _) {
                  return _FavoritesCard(
                    count: favs.length,
                    onTap: () =>
                        onOpenCollection(BookCoverTheme.favoritesCollectionId),
                    onQuickPlay: favs.isNotEmpty
                        ? () => homeManager.playCollection(
                            BookCoverTheme.favoritesCollectionId,
                          )
                        : null,
                  );
                },
              ),
            ),
          ),
        ),

        // Section label
        SliverSafeArea(
          top: false,
          bottom: false,
          sliver: SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                showTopActions ? 20 : 28,
                0,
                showTopActions ? 20 : 28,
                14,
              ),
              child: Text(
                'BOOKS OF THE BIBLE',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  letterSpacing: 1.4,
                  color: colors.inkTertiary,
                ),
              ),
            ),
          ),
        ),

        // Responsive Album Grid
        SliverSafeArea(
          top: false,
          bottom: false,
          sliver: SliverLayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.crossAxisExtent;
            final padH = showTopActions ? 20.0 : 28.0;
            final usableWidth = width - padH * 2;
            const crossAxisSpacing = 16.0;
            final int crossAxisCount;
            if (usableWidth >= 820) {
              crossAxisCount = 4;
            } else if (usableWidth >= 520) {
              crossAxisCount = 3;
            } else {
              crossAxisCount = 2;
            }

            // Compute exact height per card from the 4:5 cover ratio plus
            // text-scale-aware metadata height so cards never overflow on
            // compact phones or large accessibility text sizes.
            final cellWidth =
                (usableWidth - crossAxisSpacing * (crossAxisCount - 1)) /
                crossAxisCount;
            final coverHeight = cellWidth * 1.25;
            final textScaler = MediaQuery.textScalerOf(context);
            final metadataHeight =
                10.0 + // gap below cover
                textScaler.scale(22.0) + // title line
                3.0 + // gap between title & offline status
                textScaler.scale(17.0) + // offline status line
                6.0; // breathing room
            final mainAxisExtent = coverHeight + metadataHeight;

            return ValueListenableBuilder<List<Collection>>(
              valueListenable: homeManager.collectionsNotifier,
              builder: (context, collections, _) {
                return ValueListenableBuilder<Map<String, TrackStatus>>(
                  valueListenable: downloadManager.trackStatuses,
                  builder: (context, statuses, _) {
                    final gridSliver = SliverGrid(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: crossAxisCount,
                        mainAxisSpacing: 22,
                        crossAxisSpacing: crossAxisSpacing,
                        mainAxisExtent: mainAxisExtent,
                      ),
                      delegate: SliverChildBuilderDelegate((context, index) {
                        final collection = collections[index];
                        final downloaded = homeManager.downloadedCount(
                          collection.tracks,
                          statuses,
                        );
                        return _AlbumGridCard(
                          collection: collection,
                          downloadedCount: downloaded,
                          onTap: () => onOpenCollection(collection.id),
                        );
                      }, childCount: collections.length),
                    );

                    if (!hasFloatingMiniPlayer) {
                      return SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          padH,
                          0,
                          padH,
                          MiniPlayerBar.scrollBottomPadding(
                            context,
                            hasTrack: false,
                            basePadding: bottomPadding,
                          ),
                        ),
                        sliver: gridSliver,
                      );
                    }

                    return ValueListenableBuilder<MediaItem?>(
                      valueListenable: audioManager.currentSongNotifier,
                      builder: (context, currentMedia, _) {
                        return SliverPadding(
                          padding: EdgeInsets.fromLTRB(
                            padH,
                            0,
                            padH,
                            MiniPlayerBar.scrollBottomPadding(
                              context,
                              hasTrack: currentMedia != null,
                              basePadding: bottomPadding,
                            ),
                          ),
                          sliver: gridSliver,
                        );
                      },
                    );
                  },
                );
              },
            );
          },
        ),
        ),
      ],
    );
  }
}

class _FavoritesCard extends StatelessWidget {
  final int count;
  final VoidCallback onTap;
  final VoidCallback? onQuickPlay;

  const _FavoritesCard({
    required this.count,
    required this.onTap,
    this.onQuickPlay,
  });

  @override
  Widget build(BuildContext context) {
    final colors = EditorialColors.of(context);
    final palette = BookCoverTheme.favoritesPalette;

    return Material(
      color: colors.surfaceElevated,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: colors.borderSubtle),
          ),
          child: Row(
            children: [
              Stack(
                alignment: Alignment.center,
                children: [
                  BookCoverCard(
                    title: 'Favorites',
                    palette: palette,
                    size: BookCoverSize.micro,
                    width: 52,
                    height: 52,
                  ),
                  const Icon(
                    Icons.favorite_rounded,
                    size: 18,
                    color: Color(0xFFFAF5EC),
                  ),
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Favorites',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontFamily: AppTheme.displayFont),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      count == 0
                          ? 'Tap the heart on any song to save it here'
                          : '$count saved ${count == 1 ? 'song' : 'songs'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (onQuickPlay != null)
                IconButton.filledTonal(
                  onPressed: onQuickPlay,
                  icon: const Icon(Icons.play_arrow_rounded),
                  style: IconButton.styleFrom(
                    backgroundColor: palette.primary.withValues(alpha: 0.14),
                    foregroundColor: palette.primary,
                  ),
                  tooltip: 'Play Favorites',
                )
              else
                Icon(Icons.chevron_right_rounded, color: colors.inkTertiary),
            ],
          ),
        ),
      ),
    );
  }
}

class _AlbumGridCard extends StatelessWidget {
  final Collection collection;
  final int downloadedCount;
  final VoidCallback onTap;

  const _AlbumGridCard({
    required this.collection,
    required this.downloadedCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = EditorialColors.of(context);
    final palette = BookCoverTheme.forCollection(collection);
    final total = collection.tracks.length;
    final allOffline = total > 0 && downloadedCount == total;

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BookCoverCard(
            title: collection.title,
            subtitle: collection.subtitle,
            eyebrow: '$total ${total == 1 ? 'song' : 'songs'}',
            palette: palette,
            size: BookCoverSize.card,
          ),
          const SizedBox(height: 10),
          Text(
            collection.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: colors.inkPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Icon(
                allOffline
                    ? Icons.offline_pin_rounded
                    : Icons.cloud_outlined,
                size: 13,
                color: allOffline ? colors.success : colors.inkTertiary,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  allOffline
                      ? '$total offline'
                      : '$downloadedCount / $total offline',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: allOffline ? colors.success : colors.inkSecondary,
                    fontSize: 11.5,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
