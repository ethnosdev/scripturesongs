import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:scripturesongs/models/catalog_models.dart';
import 'package:scripturesongs/services/download_manager.dart';
import 'package:scripturesongs/services/service_locator.dart';
import 'package:scripturesongs/ui/about/about_screen.dart';
import 'package:scripturesongs/ui/album/album_detail_screen.dart';
import 'package:scripturesongs/ui/downloads/downloads_screen.dart';
import 'package:scripturesongs/ui/home/albums_home_screen.dart';
import 'package:scripturesongs/ui/home/home_manager.dart';
import 'package:scripturesongs/ui/player/mini_player_bar.dart';
import 'package:scripturesongs/ui/player/now_playing_view.dart';
import 'package:scripturesongs/ui/settings/settings_screen.dart';
import 'package:scripturesongs/ui/theme/app_theme.dart';
import 'package:scripturesongs/ui/theme/book_cover_theme.dart';

enum ShellDestination { library, favorites, downloads, settings, about }

class AdaptiveShell extends StatefulWidget {
  const AdaptiveShell({super.key});

  @override
  State<AdaptiveShell> createState() => _AdaptiveShellState();
}

class _AdaptiveShellState extends State<AdaptiveShell>
    with WidgetsBindingObserver {
  final _homeManager = getIt<HomeManager>();
  final _downloadManager = getIt<DownloadManager>();

  ShellDestination _destination = ShellDestination.library;
  String? _selectedCollectionId;
  bool _theaterMode = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _downloadManager.errorNotifier.addListener(_showErrorSnackBar);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_requestNotificationPermissionIfNeeded());
    });
  }

  Future<void> _requestNotificationPermissionIfNeeded() async {
    if (kIsWeb || !Platform.isAndroid || !mounted) return;
    try {
      final status = await Permission.notification.status;
      if (mounted && status.isDenied) {
        await Permission.notification.request();
      }
    } catch (e) {
      debugPrint('Notification permission request failed: $e');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _downloadManager.errorNotifier.removeListener(_showErrorSnackBar);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _homeManager.saveCurrentState();
    }
  }

  void _showErrorSnackBar() {
    final msg = _downloadManager.errorNotifier.value;
    if (msg != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      _downloadManager.errorNotifier.value = null;
    }
  }

  void _selectDestination(ShellDestination dest) {
    setState(() {
      _destination = dest;
      if (dest == ShellDestination.library) {
        _selectedCollectionId = null;
      } else if (dest == ShellDestination.favorites) {
        _selectedCollectionId = BookCoverTheme.favoritesCollectionId;
      } else {
        _selectedCollectionId = null;
      }
    });
  }

  void _openCollectionCompact(BuildContext context, String collectionId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          body: Stack(
            children: [
              AlbumDetailScreen(
                collectionId: collectionId,
                showBackButton: true,
              ),
              const Align(
                alignment: Alignment.bottomCenter,
                child: MiniPlayerBar(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openDownloadsCompact(BuildContext context) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const DownloadsScreen()));
  }

  void _openSettingsCompact(BuildContext context) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen()));
  }

  void _toggleTheater() {
    setState(() => _theaterMode = !_theaterMode);
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (_theaterMode) {
            setState(() => _theaterMode = false);
          }
        },
      },
      child: Focus(
        autofocus: true,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;

            if (width >= 1080) {
              return _buildExpandedDesktop(context);
            } else if (width >= 720) {
              return _buildMediumTablet(context);
            }
            return _buildCompactMobile(context);
          },
        ),
      ),
    );
  }

  // --- Compact (< 720dp): Phone stack navigation + floating MiniPlayer ---
  Widget _buildCompactMobile(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          AlbumsHomeScreen(
            showTopActions: true,
            onOpenCollection: (id) => _openCollectionCompact(context, id),
            onOpenDownloads: () => _openDownloadsCompact(context),
            onOpenSettings: () => _openSettingsCompact(context),
          ),
          const Align(alignment: Alignment.bottomCenter, child: MiniPlayerBar()),
        ],
      ),
    );
  }

  // --- Medium (720–1079dp): Left NavigationRail + Center pane + MiniPlayer ---
  Widget _buildMediumTablet(BuildContext context) {
    final colors = EditorialColors.of(context);
    final selectedIndex = switch (_destination) {
      ShellDestination.library => 0,
      ShellDestination.favorites => 1,
      ShellDestination.downloads => 2,
      ShellDestination.settings || ShellDestination.about => 3,
    };

    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            backgroundColor: colors.surface,
            selectedIndex: selectedIndex,
            labelType: NavigationRailLabelType.all,
            indicatorColor: colors.brandAccent.withValues(alpha: 0.16),
            selectedIconTheme: IconThemeData(color: colors.brandAccent),
            selectedLabelTextStyle: TextStyle(
              fontFamily: AppTheme.bodyFont,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: colors.brandAccent,
            ),
            unselectedLabelTextStyle: TextStyle(
              fontFamily: AppTheme.bodyFont,
              fontSize: 11,
              color: colors.inkSecondary,
            ),
            leading: Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 16),
              child: Icon(
                Icons.menu_book_rounded,
                color: colors.brandAccent,
                size: 26,
              ),
            ),
            onDestinationSelected: (idx) {
              _selectDestination(switch (idx) {
                0 => ShellDestination.library,
                1 => ShellDestination.favorites,
                2 => ShellDestination.downloads,
                _ => ShellDestination.settings,
              });
            },
            destinations: const [
              NavigationRailDestination(
                icon: Icon(Icons.auto_stories_outlined),
                selectedIcon: Icon(Icons.auto_stories_rounded),
                label: Text('Library'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.favorite_outline_rounded),
                selectedIcon: Icon(Icons.favorite_rounded),
                label: Text('Favorites'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.download_for_offline_outlined),
                selectedIcon: Icon(Icons.download_for_offline_rounded),
                label: Text('Downloads'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.settings_outlined),
                selectedIcon: Icon(Icons.settings_rounded),
                label: Text('Settings'),
              ),
            ],
          ),
          VerticalDivider(width: 1, color: colors.borderSubtle),
          Expanded(
            child: Stack(
              children: [
                _buildCenterPane(isDesktop: false),
                const Align(
                  alignment: Alignment.bottomCenter,
                  child: MiniPlayerBar(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- Expanded (>= 1080dp): Persistent 3-Zone Desktop Layout + Theater Mode ---
  Widget _buildExpandedDesktop(BuildContext context) {
    final colors = EditorialColors.of(context);

    if (_theaterMode) {
      return Scaffold(
        body: NowPlayingView(
          presentation: NowPlayingPresentation.theater,
          onToggleTheater: _toggleTheater,
        ),
      );
    }

    return Scaffold(
      body: Row(
        children: [
          // Zone 1: Left Navigation Sidebar
          SizedBox(
            width: 236,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border(right: BorderSide(color: colors.borderSubtle)),
              ),
              child: SafeArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 22, 16, 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Scripture Songs',
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(
                                  fontFamily: AppTheme.displayFont,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'BEREAN STANDARD BIBLE',
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  letterSpacing: 1.2,
                                  color: colors.inkTertiary,
                                ),
                          ),
                        ],
                      ),
                    ),
                    _SidebarNavItem(
                      icon: Icons.auto_stories_outlined,
                      selectedIcon: Icons.auto_stories_rounded,
                      label: 'Library',
                      selected:
                          _destination == ShellDestination.library &&
                          _selectedCollectionId == null,
                      onTap: () => _selectDestination(ShellDestination.library),
                    ),
                    _SidebarNavItem(
                      icon: Icons.favorite_outline_rounded,
                      selectedIcon: Icons.favorite_rounded,
                      label: 'Favorites',
                      selected: _destination == ShellDestination.favorites,
                      onTap: () =>
                          _selectDestination(ShellDestination.favorites),
                    ),
                    _SidebarNavItem(
                      icon: Icons.download_for_offline_outlined,
                      selectedIcon: Icons.download_for_offline_rounded,
                      label: 'Downloads',
                      selected: _destination == ShellDestination.downloads,
                      onTap: () =>
                          _selectDestination(ShellDestination.downloads),
                    ),
                    _SidebarNavItem(
                      icon: Icons.settings_outlined,
                      selectedIcon: Icons.settings_rounded,
                      label: 'Settings',
                      selected:
                          _destination == ShellDestination.settings ||
                          _destination == ShellDestination.about,
                      onTap: () =>
                          _selectDestination(ShellDestination.settings),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      child: Divider(),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 16, 8),
                      child: Text(
                        'COLLECTIONS',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          letterSpacing: 1.3,
                          color: colors.inkTertiary,
                        ),
                      ),
                    ),
                    Expanded(
                      child: ValueListenableBuilder<List<Collection>>(
                        valueListenable: _homeManager.collectionsNotifier,
                        builder: (context, collections, _) {
                          return ListView.builder(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            itemCount: collections.length,
                            itemBuilder: (context, index) {
                              final col = collections[index];
                              final palette = BookCoverTheme.forCollection(col);
                              final selected =
                                  _destination == ShellDestination.library &&
                                  _selectedCollectionId == col.id;
                              return _SidebarCollectionItem(
                                title: col.title,
                                color: palette.primary,
                                selected: selected,
                                onTap: () {
                                  setState(() {
                                    _destination = ShellDestination.library;
                                    _selectedCollectionId = col.id;
                                  });
                                },
                              );
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Zone 2: Center Browse / Tracklist Pane
          Expanded(child: _buildCenterPane(isDesktop: true)),

          // Zone 3: Persistent Live Now Playing / Lyrics Pane
          SizedBox(
            width: 400,
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border(left: BorderSide(color: colors.borderSubtle)),
              ),
              child: NowPlayingView(
                presentation: NowPlayingPresentation.panel,
                onToggleTheater: _toggleTheater,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCenterPane({required bool isDesktop}) {
    final hasMiniPlayer = !isDesktop;
    const baseBottomPad = MiniPlayerBar.defaultBottomPadding;

    if (_selectedCollectionId != null) {
      return AlbumDetailScreen(
        collectionId: _selectedCollectionId!,
        showBackButton: _destination == ShellDestination.library,
        onBack: () => setState(() => _selectedCollectionId = null),
        hasFloatingMiniPlayer: hasMiniPlayer,
        bottomPadding: baseBottomPad,
      );
    }

    switch (_destination) {
      case ShellDestination.library:
        return AlbumsHomeScreen(
          showTopActions: false,
          hasFloatingMiniPlayer: hasMiniPlayer,
          bottomPadding: baseBottomPad,
          onOpenCollection: (id) {
            setState(() {
              if (id == BookCoverTheme.favoritesCollectionId) {
                _destination = ShellDestination.favorites;
                _selectedCollectionId = id;
              } else {
                _destination = ShellDestination.library;
                _selectedCollectionId = id;
              }
            });
          },
        );
      case ShellDestination.favorites:
        return AlbumDetailScreen(
          collectionId: BookCoverTheme.favoritesCollectionId,
          showBackButton: false,
          hasFloatingMiniPlayer: hasMiniPlayer,
          bottomPadding: baseBottomPad,
        );
      case ShellDestination.downloads:
        return DownloadsScreen(
          embedded: true,
          hasFloatingMiniPlayer: hasMiniPlayer,
          bottomPadding: baseBottomPad,
        );
      case ShellDestination.settings:
        return SettingsScreen(
          embedded: true,
          onOpenAbout: () =>
              setState(() => _destination = ShellDestination.about),
        );
      case ShellDestination.about:
        return AboutScreen(
          embedded: true,
          onBack: () =>
              setState(() => _destination = ShellDestination.settings),
        );
    }
  }
}

class _SidebarNavItem extends StatelessWidget {
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SidebarNavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = EditorialColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Material(
        color: selected
            ? colors.brandAccent.withValues(alpha: 0.14)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(
                  selected ? selectedIcon : icon,
                  size: 19,
                  color: selected ? colors.brandAccent : colors.inkSecondary,
                ),
                const SizedBox(width: 12),
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? colors.inkPrimary : colors.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SidebarCollectionItem extends StatelessWidget {
  final String title;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _SidebarCollectionItem({
    required this.title,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = EditorialColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: selected ? colors.surfaceElevated : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              children: [
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                      color: selected ? colors.inkPrimary : colors.inkSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
