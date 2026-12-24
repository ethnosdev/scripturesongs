import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:material_ui/material_ui.dart';
import 'package:scripturesongs/app_state.dart';
import 'package:scripturesongs/models/catalog_models.dart';
import 'package:scripturesongs/services/api_service.dart';
import 'package:scripturesongs/services/audio_manager.dart';
import 'package:scripturesongs/services/download_manager.dart';
import 'package:scripturesongs/services/lyrics_service.dart';
import 'package:scripturesongs/services/storage_service.dart';
import 'package:scripturesongs/services/user_settings.dart';
import 'package:scripturesongs/services/wakelock_service.dart';
import 'package:scripturesongs/ui/about/about_screen.dart';
import 'package:scripturesongs/ui/album/album_detail_screen.dart';
import 'package:scripturesongs/ui/downloads/downloads_screen.dart';
import 'package:scripturesongs/ui/home/home_manager.dart';
import 'package:scripturesongs/ui/onboarding/onboarding_screen.dart';
import 'package:scripturesongs/ui/player/mini_player_bar.dart';
import 'package:scripturesongs/ui/player/now_playing_view.dart';
import 'package:scripturesongs/ui/settings/settings_screen.dart';
import 'package:scripturesongs/ui/shell/adaptive_shell.dart';
import 'package:scripturesongs/ui/theme/app_theme.dart';
import 'package:scripturesongs/ui/theme/book_cover_theme.dart';
import 'package:scripturesongs/ui/widgets/ambient_backdrop.dart';

class _FakeApiService extends ApiService {
  final Catalog _cat;
  _FakeApiService(this._cat);
  @override
  Future<Catalog> getCatalog() async => _cat;
  @override
  Future<Collection?> getCollection(String id) async {
    for (final c in _cat.collections) {
      if (c.id == id) return c;
    }
    return null;
  }
}

class _FakeAudioManager implements AudioManager {
  @override
  final currentSongNotifier = ValueNotifier<MediaItem?>(
    const MediaItem(
      id: 'phil_1_grace_peace',
      title: 'Grace and peace to you',
      artist: 'Philippians 1:1-2',
    ),
  );
  @override
  final isFirstSongNotifier = ValueNotifier<bool>(true);
  @override
  final isLastSongNotifier = ValueNotifier<bool>(false);
  @override
  final playButtonNotifier = ValueNotifier<ButtonState>(ButtonState.paused);
  @override
  final loopModeNotifier = ValueNotifier<LoopMode>(LoopMode.off);
  @override
  final progressNotifier = ValueNotifier<ProgressBarState>(
    ProgressBarState(
      current: const Duration(seconds: 25),
      buffered: const Duration(seconds: 60),
      total: const Duration(seconds: 170),
    ),
  );

  @override
  void stop() {}
  @override
  void play() {}
  @override
  void pause() {}
  @override
  void seek(Duration position) {}
  @override
  void previous() {}
  @override
  Future<bool> next() async => false;
  @override
  Future<void> seekToIndex(int index) async {}
  @override
  Future<void> seekToStats(int index) async {}
  @override
  void cycleLoopMode() {}
  @override
  int getIndexForTrackId(String trackId) => 0;
  @override
  Future<void> setPlaylist(
    List<Track> tracks,
    List<String> filePaths, {
    String? initialTrackId,
    Duration? initialPosition,
  }) async {}
  @override
  void dispose() {}
}

class _FakeDownloadManager implements DownloadManager {
  @override
  final trackStatuses = ValueNotifier<Map<String, TrackStatus>>({});
  @override
  final trackProgresses = ValueNotifier<Map<String, double>>({});
  @override
  final errorNotifier = ValueNotifier<String?>(null);
  @override
  Future<void> init() async {}
  @override
  Future<Version> getActiveVersion(Track track) async => track.versions.first;
  @override
  Future<bool> downloadTrack(Track track) async => false;
  @override
  Future<void> deleteTrack(Track track) async {}
  @override
  Future<void> downloadCollection(Collection collection) async {}
  @override
  Future<void> deleteCollection(Collection collection) async {}
}

class _FakeUserSettings extends UserSettings {
  @override
  Future<ThemeMode> getThemeMode() async => ThemeMode.light;
  @override
  Future<void> setThemeMode(ThemeMode themeMode) async {}
  @override
  Future<List<String>> getFavoriteSongIds() async => [];
  @override
  Future<void> setFavoriteSongIds(List<String> ids) async {}
  @override
  Future<Map<String, dynamic>?> getPlaybackState() async => null;
}

void main() {
  final sampleCatalog = Catalog(
    collections: [
      Collection(
        id: 'philippians',
        title: 'Philippians',
        subtitle: 'Epistle of Joy',
        accentHex: '#7D3238',
        motif: 'arch',
        tracks: [
          Track(
            id: 'phil_1_grace_peace',
            title: 'Grace and peace to you',
            reference: 'Philippians 1:1-2',
            versions: [
              Version(id: 'phil_1_grace_peace_v1', url: 'https://example.com/1'),
            ],
          ),
          Track(
            id: 'phil_4_greet_saints',
            title: 'Greet all the saints in Christ Jesus',
            reference: 'Philippians 4:21-23',
            versions: [
              Version(id: 'phil_4_greet_saints_v1', url: 'https://example.com/2'),
            ],
          ),
        ],
      ),
      Collection(
        id: '1john',
        title: '1 John',
        subtitle: 'Word of Life',
        accentHex: '#243B55',
        motif: 'compass',
        tracks: [
          Track(
            id: '1john_1_word_of_life',
            title: 'The Word of life',
            reference: '1 John 1:1-4',
            versions: [
              Version(id: '1john_1_word_of_life_v1', url: 'https://example.com/3'),
            ],
          ),
        ],
      ),
      Collection(
        id: 'jude',
        title: 'Jude',
        subtitle: 'Contend for the Faith',
        accentHex: '#2F4A3C',
        motif: 'botanical',
        tracks: [
          Track(
            id: 'jude_1_mercy',
            title: 'Mercy, peace, and love',
            reference: 'Jude 1-2',
            versions: [
              Version(id: 'jude_1_mercy_v1', url: 'https://example.com/4'),
            ],
          ),
        ],
      ),
    ],
  );

  setUp(() async {
    final getIt = GetIt.instance;
    await getIt.reset();
    final api = _FakeApiService(sampleCatalog);
    final storage = StorageService();
    final settings = _FakeUserSettings();
    final downloads = _FakeDownloadManager();
    final audio = _FakeAudioManager();
    final lyrics = LyricsService();
    final appState = AppState(settings);
    final home = HomeManager(
      apiService: api,
      audioManager: audio,
      downloadManager: downloads,
      storageService: storage,
      userSettings: settings,
    );
    await home.init();

    getIt.registerSingleton<ApiService>(api);
    getIt.registerSingleton<StorageService>(storage);
    getIt.registerSingleton<UserSettings>(settings);
    getIt.registerSingleton<DownloadManager>(downloads);
    getIt.registerSingleton<AudioManager>(audio);
    getIt.registerSingleton<LyricsService>(lyrics);
    getIt.registerSingleton<AppState>(appState);
    getIt.registerSingleton<HomeManager>(home);
    getIt.registerSingleton<WakelockService>(
      WakelockService(setEnabled: (_) async {}),
    );
  });

  tearDown(() async {
    await GetIt.instance.reset();
  });

  final viewports = <String, Size>{
    'small_phone_360x780': const Size(360, 780),
    'se_phone_375x667': const Size(375, 667),
    'iphone_390x844': const Size(390, 844),
    'large_phone_430x932': const Size(430, 932),
  };

  for (final entry in viewports.entries) {
    final name = entry.key;
    final size = entry.value;

    for (final textScale in [1.0, 1.3]) {
      testWidgets('No overflow on $name (textScale=$textScale)', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final failures = <String>[];
        Future<void> pumpScreen(String label, Widget widget) async {
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.light(),
              darkTheme: AppTheme.dark(),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(textScale),
                ),
                child: child!,
              ),
              home: widget,
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 200));
          dynamic err;
          while ((err = tester.takeException()) != null) {
            failures.add('$label: $err');
          }
        }

        await pumpScreen('AdaptiveShell', const AdaptiveShell());
        await pumpScreen(
          'AlbumDetailScreen (philippians)',
          const Scaffold(
            body: Stack(
              children: [
                AlbumDetailScreen(collectionId: 'philippians'),
                Align(alignment: Alignment.bottomCenter, child: MiniPlayerBar()),
              ],
            ),
          ),
        );
        await pumpScreen(
          'AlbumDetailScreen (favorites)',
          const Scaffold(
            body: AlbumDetailScreen(
              collectionId: BookCoverTheme.favoritesCollectionId,
            ),
          ),
        );
        await pumpScreen(
          'NowPlayingView (modal)',
          const Scaffold(
            body: NowPlayingView(presentation: NowPlayingPresentation.modal),
          ),
        );
        await pumpScreen('DownloadsScreen', const DownloadsScreen());
        await pumpScreen('SettingsScreen', const SettingsScreen());
        await pumpScreen('AboutScreen', const AboutScreen());
        await pumpScreen('OnboardingScreen', const OnboardingScreen());

        expect(failures, isEmpty, reason: failures.join('\n---\n'));
      });
    }
  }

  for (final textScale in [1.0, 1.3]) {
    testWidgets(
      'Home bottom card clears MiniPlayerBar with system nav inset (textScale=$textScale)',
      (tester) async {
        const viewport = Size(360, 780);
        const safePadding = EdgeInsets.only(top: 44, bottom: 48);
        tester.view.physicalSize = viewport;
        tester.view.devicePixelRatio = 1.0;
        tester.view.padding = const FakeViewPadding(top: 44, bottom: 48);
        tester.view.viewPadding = const FakeViewPadding(top: 44, bottom: 48);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPadding);
        addTearDown(tester.view.resetViewPadding);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                padding: safePadding,
                viewPadding: safePadding,
                textScaler: TextScaler.linear(textScale),
              ),
              child: child!,
            ),
            home: const AdaptiveShell(),
          ),
        );
        await tester.pumpAndSettle();

        final scrollable = find.byType(Scrollable).first;
        final scrollState = tester.state<ScrollableState>(scrollable);
        scrollState.position.jumpTo(scrollState.position.maxScrollExtent);
        await tester.pumpAndSettle();

        final judeCardOffline = find.text('0 / 1 offline').last;
        final offlineRect = tester.getRect(judeCardOffline);
        final miniPlayerMaterial = find.descendant(
          of: find.byType(MiniPlayerBar),
          matching: find.byType(Material),
        );
        final miniPlayerRect = tester.getRect(miniPlayerMaterial.first);

        expect(
          offlineRect.bottom,
          lessThanOrEqualTo(miniPlayerRect.top - 12),
          reason:
              'Jude offline label (${offlineRect.bottom}) should sit clearly above MiniPlayerBar (${miniPlayerRect.top})',
        );

        // Verify padding collapses back when miniplayer hides.
        final expandedMaxExtent = scrollState.position.maxScrollExtent;
        final audio = GetIt.instance<AudioManager>() as _FakeAudioManager;
        audio.currentSongNotifier.value = null;
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: find.byType(MiniPlayerBar),
            matching: find.byType(Material),
          ),
          findsNothing,
        );
        expect(
          scrollState.position.maxScrollExtent,
          lessThan(expandedMaxExtent),
        );
      },
    );
  }

  testWidgets(
    'NowPlayingSheet preserves top/bottom safe areas and sets light overlay icons',
    (tester) async {
      const viewport = Size(390, 844);
      const topInset = 44.0;
      const bottomInset = 34.0;
      tester.view.physicalSize = viewport;
      tester.view.devicePixelRatio = 1.0;
      tester.view.padding = const FakeViewPadding(
        top: topInset,
        bottom: bottomInset,
      );
      tester.view.viewPadding = const FakeViewPadding(
        top: topInset,
        bottom: bottomInset,
      );
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.view.resetViewPadding);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const AdaptiveShell(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(MiniPlayerBar));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      final backdropRect = tester.getRect(find.byType(AmbientBackdrop));
      expect(backdropRect.top, equals(0));
      expect(backdropRect.bottom, equals(viewport.height));

      final minimizeRect = tester.getRect(
        find.byIcon(Icons.keyboard_arrow_down_rounded),
      );
      final titleRect = tester.getRect(
        find.descendant(
          of: find.byType(NowPlayingView),
          matching: find.text('Grace and peace to you'),
        ).first,
      );
      final lyricsRect = tester.getRect(
        find.byWidgetPredicate(
          (w) =>
              w is Icon &&
              (w.icon == Icons.lyrics_outlined ||
                  w.icon == Icons.lyrics_rounded),
        ),
      );

      expect(minimizeRect.top, greaterThanOrEqualTo(topInset + 10));
      expect(titleRect.top, greaterThanOrEqualTo(topInset + 10));
      expect(lyricsRect.top, greaterThanOrEqualTo(topInset + 10));

      final shareRect = tester.getRect(find.byIcon(Icons.ios_share_rounded));
      expect(shareRect.bottom, lessThanOrEqualTo(viewport.height - bottomInset));

      final annotatedRegion = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
        find.descendant(
          of: find.byType(NowPlayingView),
          matching: find.byWidgetPredicate(
            (w) => w is AnnotatedRegion<SystemUiOverlayStyle>,
          ),
        ),
      );
      expect(
        annotatedRegion.value.statusBarIconBrightness,
        equals(Brightness.light),
      );
      expect(annotatedRegion.value.statusBarBrightness, equals(Brightness.dark));
      expect(
        annotatedRegion.value.systemNavigationBarIconBrightness,
        equals(Brightness.light),
      );
    },
  );
}
