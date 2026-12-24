import 'package:just_audio_background/just_audio_background.dart';
import 'package:material_ui/material_ui.dart';
import 'package:scripturesongs/models/catalog_models.dart';
import 'package:scripturesongs/services/api_service.dart';
import 'package:scripturesongs/services/audio_manager.dart';
import 'package:scripturesongs/services/download_manager.dart';
import 'package:scripturesongs/services/service_locator.dart';
import 'package:scripturesongs/ui/player/mini_player_bar.dart';
import 'package:scripturesongs/ui/theme/app_theme.dart';
import 'package:scripturesongs/ui/theme/book_cover_theme.dart';
import 'package:scripturesongs/ui/widgets/book_cover_card.dart';

class DownloadsScreen extends StatefulWidget {
  final bool embedded;
  final bool hasFloatingMiniPlayer;
  final double bottomPadding;

  const DownloadsScreen({
    super.key,
    this.embedded = false,
    this.hasFloatingMiniPlayer = false,
    this.bottomPadding = MiniPlayerBar.defaultBottomPadding,
  });

  @override
  State<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends State<DownloadsScreen> {
  @override
  void initState() {
    super.initState();
    if (!widget.embedded) {
      getIt<DownloadManager>().errorNotifier.addListener(_showErrorSnackBar);
    }
  }

  @override
  void dispose() {
    if (!widget.embedded) {
      getIt<DownloadManager>().errorNotifier.removeListener(_showErrorSnackBar);
    }
    super.dispose();
  }

  void _showErrorSnackBar() {
    final errorMsg = getIt<DownloadManager>().errorNotifier.value;
    if (errorMsg != null && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(errorMsg)));
      getIt<DownloadManager>().errorNotifier.value = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final apiService = getIt<ApiService>();
    final audioManager = getIt<AudioManager>();
    final colors = EditorialColors.of(context);

    final body = FutureBuilder<Catalog>(
      future: apiService.getCatalog(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final catalog = snapshot.data!;
        Widget buildList(double resolvedBottomPadding) {
          final safePadding = MediaQuery.paddingOf(context);
          final baseH = widget.embedded ? 28.0 : 16.0;
          return ListView.builder(
            padding: EdgeInsets.fromLTRB(
              baseH + safePadding.left,
              widget.embedded ? 28 : 12,
              baseH + safePadding.right,
              resolvedBottomPadding,
            ),
            itemCount: catalog.collections.length + (widget.embedded ? 1 : 0),
            itemBuilder: (context, index) {
              if (widget.embedded && index == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'OFFLINE LIBRARY',
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          letterSpacing: 1.4,
                          color: colors.inkTertiary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Downloads',
                        style: Theme.of(context).textTheme.displayMedium,
                      ),
                    ],
                  ),
                );
              }
              final colIndex = widget.embedded ? index - 1 : index;
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: _CollectionDownloadCard(
                  collection: catalog.collections[colIndex],
                ),
              );
            },
          );
        }

        if (!widget.hasFloatingMiniPlayer) {
          return buildList(
            MiniPlayerBar.scrollBottomPadding(
              context,
              hasTrack: false,
              basePadding: widget.bottomPadding,
            ),
          );
        }

        return ValueListenableBuilder<MediaItem?>(
          valueListenable: audioManager.currentSongNotifier,
          builder: (context, currentMedia, _) {
            return buildList(
              MiniPlayerBar.scrollBottomPadding(
                context,
                hasTrack: currentMedia != null,
                basePadding: widget.bottomPadding,
              ),
            );
          },
        );
      },
    );

    if (widget.embedded) return body;

    return Scaffold(
      appBar: AppBar(title: const Text('Downloads')),
      body: body,
    );
  }
}

class _CollectionDownloadCard extends StatelessWidget {
  final Collection collection;
  const _CollectionDownloadCard({required this.collection});

  Future<void> _confirmDeleteAll(
    BuildContext context,
    DownloadManager manager,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Delete Downloads'),
          content: Text(
            'Are you sure you want to delete all downloaded songs for ${collection.title}?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Delete All'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      manager.deleteCollection(collection);
    }
  }

  @override
  Widget build(BuildContext context) {
    final downloadManager = getIt<DownloadManager>();
    final colors = EditorialColors.of(context);
    final palette = BookCoverTheme.forCollection(collection);

    return ValueListenableBuilder<Map<String, TrackStatus>>(
      valueListenable: downloadManager.trackStatuses,
      builder: (context, statuses, _) {
        final total = collection.tracks.length;
        final downloaded = collection.tracks
            .where((t) => statuses[t.id] == TrackStatus.downloaded)
            .length;
        final allDownloaded = total > 0 && downloaded == total;

        return Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 8,
              ),
              childrenPadding: const EdgeInsets.only(bottom: 10),
              leading: BookCoverCard(
                title: collection.title,
                palette: palette,
                size: BookCoverSize.micro,
              ),
              title: Text(
                collection.title,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontFamily: AppTheme.displayFont,
                ),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  allDownloaded
                      ? '$total of $total downloaded · Offline Ready'
                      : '$downloaded of $total downloaded',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: allDownloaded ? colors.success : colors.inkSecondary,
                  ),
                ),
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: FilledButton.tonalIcon(
                          icon: const Icon(Icons.download_rounded, size: 18),
                          label: const Text(
                            'Download All',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onPressed: allDownloaded
                              ? null
                              : () => downloadManager.downloadCollection(
                                  collection,
                                ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.delete_outline, size: 18),
                          label: const Text(
                            'Delete All',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onPressed: downloaded == 0
                              ? null
                              : () => _confirmDeleteAll(
                                  context,
                                  downloadManager,
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(indent: 16, endIndent: 16),
                ...collection.tracks.map(
                  (track) => _TrackDownloadTile(track: track),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TrackDownloadTile extends StatelessWidget {
  final Track track;
  const _TrackDownloadTile({required this.track});

  @override
  Widget build(BuildContext context) {
    final downloadManager = getIt<DownloadManager>();
    final colors = EditorialColors.of(context);

    return ValueListenableBuilder<Map<String, TrackStatus>>(
      valueListenable: downloadManager.trackStatuses,
      builder: (context, statuses, _) {
        final status = statuses[track.id] ?? TrackStatus.notDownloaded;
        return ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 18),
          title: Text(
            track.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w500,
              color: colors.inkPrimary,
            ),
          ),
          subtitle: Text(
            track.reference,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: colors.inkSecondary),
          ),
          trailing: _buildAction(status, downloadManager, colors),
        );
      },
    );
  }

  Widget _buildAction(
    TrackStatus status,
    DownloadManager manager,
    EditorialColors colors,
  ) {
    if (status == TrackStatus.downloading) {
      return ValueListenableBuilder<Map<String, double>>(
        valueListenable: manager.trackProgresses,
        builder: (context, progresses, _) {
          final progress = progresses[track.id] ?? 0.0;
          return Padding(
            padding: const EdgeInsets.all(12),
            child: SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                value: progress,
                strokeWidth: 2.5,
                color: colors.brandAccent,
              ),
            ),
          );
        },
      );
    } else if (status == TrackStatus.notDownloaded) {
      return IconButton(
        icon: Icon(Icons.cloud_download_outlined, color: colors.inkSecondary),
        tooltip: 'Download track',
        onPressed: () => manager.downloadTrack(track),
      );
    } else {
      return IconButton(
        icon: Icon(Icons.delete_outline_rounded, color: colors.inkTertiary),
        tooltip: 'Delete download',
        onPressed: () => manager.deleteTrack(track),
      );
    }
  }
}
