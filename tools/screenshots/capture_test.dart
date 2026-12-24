import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:material_ui/material_ui.dart';
import 'package:scripturesongs/app_state.dart';
import 'package:scripturesongs/models/catalog_models.dart';
import 'package:scripturesongs/models/lyrics_models.dart';
import 'package:scripturesongs/services/api_service.dart';
import 'package:scripturesongs/services/audio_manager.dart';
import 'package:scripturesongs/services/download_manager.dart';
import 'package:scripturesongs/services/lyrics_service.dart';
import 'package:scripturesongs/services/storage_service.dart';
import 'package:scripturesongs/services/user_settings.dart';
import 'package:scripturesongs/services/wakelock_service.dart';
import 'package:scripturesongs/ui/album/album_detail_screen.dart';
import 'package:scripturesongs/ui/downloads/downloads_screen.dart';
import 'package:scripturesongs/ui/home/home_manager.dart';
import 'package:scripturesongs/ui/player/mini_player_bar.dart';
import 'package:scripturesongs/ui/player/now_playing_view.dart';
import 'package:scripturesongs/ui/shell/adaptive_shell.dart';
import 'package:scripturesongs/ui/theme/app_theme.dart';

class _ScreenshotApiService extends ApiService {
  final Catalog _catalog;
  _ScreenshotApiService(this._catalog);

  @override
  Future<Catalog> getCatalog() async => _catalog;

  @override
  Future<Collection?> getCollection(String id) async {
    for (final c in _catalog.collections) {
      if (c.id == id) return c;
    }
    return null;
  }
}

class _ScreenshotAudioManager implements AudioManager {
  @override
  final currentSongNotifier = ValueNotifier<MediaItem?>(null);
  @override
  final isFirstSongNotifier = ValueNotifier<bool>(false);
  @override
  final isLastSongNotifier = ValueNotifier<bool>(false);
  @override
  final playButtonNotifier = ValueNotifier<ButtonState>(ButtonState.playing);
  @override
  final loopModeNotifier = ValueNotifier<LoopMode>(LoopMode.off);
  @override
  final progressNotifier = ValueNotifier<ProgressBarState>(
    ProgressBarState(
      current: Duration.zero,
      buffered: const Duration(minutes: 3),
      total: const Duration(minutes: 3),
    ),
  );

  void setNowPlaying({
    required Track track,
    required Duration current,
    required Duration total,
    ButtonState buttonState = ButtonState.playing,
  }) {
    currentSongNotifier.value = MediaItem(
      id: track.id,
      title: track.title,
      artist: track.reference,
    );
    playButtonNotifier.value = buttonState;
    progressNotifier.value = ProgressBarState(
      current: current,
      buffered: total,
      total: total,
    );
  }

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

class _ScreenshotDownloadManager implements DownloadManager {
  @override
  final trackStatuses = ValueNotifier<Map<String, TrackStatus>>({});
  @override
  final trackProgresses = ValueNotifier<Map<String, double>>({});
  @override
  final errorNotifier = ValueNotifier<String?>(null);

  void markAllDownloaded(Catalog catalog) {
    final map = <String, TrackStatus>{};
    for (final col in catalog.collections) {
      for (final track in col.tracks) {
        map[track.id] = TrackStatus.downloaded;
      }
    }
    trackStatuses.value = map;
  }

  @override
  Future<void> init() async {}
  @override
  Future<Version> getActiveVersion(Track track) async => track.versions.first;
  @override
  Future<bool> downloadTrack(Track track) async => true;
  @override
  Future<void> deleteTrack(Track track) async {}
  @override
  Future<void> downloadCollection(Collection collection) async {}
  @override
  Future<void> deleteCollection(Collection collection) async {}
}

class _PreloadedLyricsService extends LyricsService {
  final Map<String, SyncedLyrics> _preloaded;
  _PreloadedLyricsService(this._preloaded);

  @override
  Future<SyncedLyrics?> getLyricsForVersion(String versionId) async =>
      _preloaded[versionId];

  @override
  Future<bool> hasLyricsForVersion(String versionId) async =>
      _preloaded.containsKey(versionId);

  @override
  SyncedLyrics? getCachedLyrics(String versionId) => _preloaded[versionId];
}

class _ScreenshotStorageService extends StorageService {
  @override
  Future<File> getFileForVersion(String versionId) async =>
      File('/tmp/scripturesongs_screenshot_mock/$versionId.mp3');
}

class _ScreenshotUserSettings extends UserSettings {
  final List<String> favorites;
  _ScreenshotUserSettings(this.favorites);

  @override
  Future<ThemeMode> getThemeMode() async => ThemeMode.light;
  @override
  Future<void> setThemeMode(ThemeMode themeMode) async {}
  @override
  Future<List<String>> getFavoriteSongIds() async => favorites;
  @override
  Future<void> setFavoriteSongIds(List<String> ids) async {}
  @override
  Future<Map<String, dynamic>?> getPlaybackState() async => null;
}

class _DeviceSpec {
  final String name;
  final Size logicalSize;
  final double pixelRatio;
  final EdgeInsets padding;
  final bool isTablet;

  const _DeviceSpec({
    required this.name,
    required this.logicalSize,
    required this.pixelRatio,
    required this.padding,
    required this.isTablet,
  });
}

Future<void> _loadAppFonts() async {
  // Load bundled fonts from assets/fonts/ so widgets render with real typography
  final newsreader = FontLoader('Newsreader')
    ..addFont(rootBundle.load('assets/fonts/Newsreader-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Newsreader-Medium.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Newsreader-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Newsreader-Italic.ttf'));
  await newsreader.load();

  final jakarta = FontLoader('PlusJakartaSans')
    ..addFont(rootBundle.load('assets/fonts/PlusJakartaSans-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/PlusJakartaSans-Medium.ttf'))
    ..addFont(rootBundle.load('assets/fonts/PlusJakartaSans-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/PlusJakartaSans-Bold.ttf'));
  await jakarta.load();

  // Also load MaterialIcons font from FontManifest or Flutter SDK
  try {
    final manifestJson = await rootBundle.loadString('FontManifest.json');
    final manifest = jsonDecode(manifestJson) as List<dynamic>;
    for (final entry in manifest) {
      final family = entry['family'] as String?;
      if (family == null || family == 'Newsreader' || family == 'PlusJakartaSans') {
        continue;
      }
      final fonts = entry['fonts'] as List<dynamic>? ?? const [];
      final loader = FontLoader(family);
      for (final f in fonts) {
        final asset = f['asset'] as String?;
        if (asset != null) {
          loader.addFont(rootBundle.load(asset));
        }
      }
      await loader.load();
    }
  } catch (e) {
    debugPrint('Note loading FontManifest extras: $e');
  }

  // Fallback check for MaterialIcons in FLUTTER_ROOT
  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  if (flutterRoot != null) {
    final iconFile = File(
      '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
    if (iconFile.existsSync()) {
      final bytes = iconFile.readAsBytesSync();
      final loader = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
    }
  }
}

Future<Catalog> _loadRealCatalog() async {
  final raw = await rootBundle.loadString('assets/catalog.json');
  return Catalog.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}

Future<void> _waitForLyrics(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  await _pumpSettled(tester, steps: 12);
}

Future<void> _pumpSettled(WidgetTester tester, {int steps = 10}) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _captureBoundary(
  WidgetTester tester,
  GlobalKey boundaryKey,
  _DeviceSpec device,
  String slideName,
) async {
  final boundary =
      boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final outPath = 'tools/screenshots/raw/${device.name}/$slideName.png';
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: device.pixelRatio);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (byteData == null) {
      throw StateError('Failed to encode $outPath');
    }
    final file = File(outPath);
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(byteData.buffer.asUint8List());
    stderr.writeln(
      '  captured ${device.name}/$slideName.png (${byteData.lengthInBytes ~/ 1024} KB)',
    );
  });
}

Future<void> _mount(
  WidgetTester tester, {
  required GlobalKey boundaryKey,
  required _DeviceSpec device,
  required Widget child,
}) async {
  tester.view.physicalSize = device.logicalSize * device.pixelRatio;
  tester.view.devicePixelRatio = device.pixelRatio;
  await tester.pumpWidget(
    RepaintBoundary(
      key: boundaryKey,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.light,
        home: MediaQuery(
          data: MediaQueryData(
            size: device.logicalSize,
            devicePixelRatio: device.pixelRatio,
            padding: device.padding,
            viewPadding: device.padding,
            platformBrightness: Brightness.light,
          ),
          child: child,
        ),
      ),
    ),
  );
  await _pumpSettled(tester, steps: 12);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Catalog catalog;
  late Map<String, SyncedLyrics> preloadedLyrics;
  late Track philThink;
  late Track philPeace;
  late Track johnWord;
  late Track judeNow;

  const devices = [
    _DeviceSpec(
      name: 'iphone',
      logicalSize: Size(402, 874),
      pixelRatio: 3.0,
      padding: EdgeInsets.only(top: 54, bottom: 26),
      isTablet: false,
    ),
    _DeviceSpec(
      name: 'android_phone',
      logicalSize: Size(412, 915),
      pixelRatio: 3.0,
      padding: EdgeInsets.only(top: 38, bottom: 18),
      isTablet: false,
    ),
    _DeviceSpec(
      name: 'ipad',
      logicalSize: Size(1376, 1032),
      pixelRatio: 2.0,
      padding: EdgeInsets.only(top: 24, bottom: 18),
      isTablet: true,
    ),
    _DeviceSpec(
      name: 'android_tablet',
      logicalSize: Size(1280, 720),
      pixelRatio: 2.0,
      padding: EdgeInsets.only(top: 24, bottom: 14),
      isTablet: true,
    ),
    _DeviceSpec(
      name: 'iphone_duo_outer',
      logicalSize: Size(466, 678),
      pixelRatio: 3.0,
      padding: EdgeInsets.only(top: 18, right: 64, bottom: 18),
      isTablet: false,
    ),
    _DeviceSpec(
      name: 'iphone_duo_inner',
      logicalSize: Size(1426, 1003),
      pixelRatio: 2.0,
      padding: EdgeInsets.only(top: 24, bottom: 18),
      isTablet: true,
    ),
  ];

  setUpAll(() async {
    await _loadAppFonts();
    catalog = await _loadRealCatalog();

    Track findTrack(String id) {
      for (final c in catalog.collections) {
        for (final t in c.tracks) {
          if (t.id == id) return t;
        }
      }
      throw StateError('Missing track $id');
    }

    philThink = findTrack('phil_4_think_on_these');
    philPeace = findTrack('phil_4_peace_of_god');
    johnWord = findTrack('1john_1_word_of_life');
    judeNow = findTrack('jude_1_now_to_him');

    preloadedLyrics = {};
    for (final col in catalog.collections) {
      for (final track in col.tracks) {
        final vId = track.versions.first.id;
        final file = File('assets/lyrics/$vId.json');
        if (file.existsSync()) {
          final decoded =
              jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
          preloadedLyrics[vId] = SyncedLyrics.fromJson(decoded);
        }
      }
    }
  });

  Future<_ScreenshotAudioManager> resetLocator() async {
    final getIt = GetIt.instance;
    await getIt.reset();
    final api = _ScreenshotApiService(catalog);
    final storage = _ScreenshotStorageService();
    final settings = _ScreenshotUserSettings([
      philThink.id,
      philPeace.id,
      johnWord.id,
      judeNow.id,
    ]);
    final downloads = _ScreenshotDownloadManager()..markAllDownloaded(catalog);
    final audio = _ScreenshotAudioManager();
    final lyrics = _PreloadedLyricsService(preloadedLyrics);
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
    return audio;
  }

  tearDown(() async {
    await GetIt.instance.reset();
  });

  for (final device in devices) {
    testWidgets('Capture raw screenshots for ${device.name}', (tester) async {
      final prevDisableShadows = debugDisableShadows;
      debugDisableShadows = false;
      addTearDown(() {
        debugDisableShadows = prevDisableShadows;
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final boundaryKey = GlobalKey();
      final audio = await resetLocator();

      if (!device.isTablet) {
        // Slide 1: Library Home with mini-player playing "Think on These Things"
        audio.setNowPlaying(
          track: philThink,
          current: const Duration(milliseconds: 56400),
          total: const Duration(minutes: 3, seconds: 22),
        );
        await _mount(
          tester,
          boundaryKey: boundaryKey,
          device: device,
          child: const AdaptiveShell(key: ValueKey('phone_01')),
        );
        await _captureBoundary(tester, boundaryKey, device, '01_library');

        // Slide 2: Synced Lyrics Playing — "Think on These Things" (Phil 4:8-9)
        audio.setNowPlaying(
          track: philThink,
          current: const Duration(milliseconds: 56400),
          total: const Duration(minutes: 3, seconds: 22),
        );
        await _mount(
          tester,
          boundaryKey: boundaryKey,
          device: device,
          child: Scaffold(
            body: NowPlayingView(
              key: const ValueKey('phone_02'),
              presentation: NowPlayingPresentation.modal,
              systemInsets: device.padding,
              onCollapse: () {},
            ),
          ),
        );
        await _waitForLyrics(tester);
        await _captureBoundary(tester, boundaryKey, device, '02_lyrics');

        // Slide 3: Album Detail Tracklist — 1 John (indigo)
        audio.setNowPlaying(
          track: johnWord,
          current: const Duration(seconds: 32),
          total: const Duration(minutes: 2, seconds: 54),
        );
        await _mount(
          tester,
          boundaryKey: boundaryKey,
          device: device,
          child: const Scaffold(
            key: ValueKey('phone_03'),
            body: Stack(
              children: [
                AlbumDetailScreen(
                  collectionId: '1john',
                  showBackButton: true,
                ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: MiniPlayerBar(),
                ),
              ],
            ),
          ),
        );
        await _captureBoundary(tester, boundaryKey, device, '03_album');

        // Slide 4: Book-Cover Now Playing — Jude ("Now to Him Who Is Able")
        audio.setNowPlaying(
          track: judeNow,
          current: const Duration(seconds: 45),
          total: const Duration(minutes: 2, seconds: 38),
        );
        await _mount(
          tester,
          boundaryKey: boundaryKey,
          device: device,
          child: Scaffold(
            body: NowPlayingView(
              key: const ValueKey('phone_04'),
              presentation: NowPlayingPresentation.modal,
              systemInsets: device.padding,
              onCollapse: () {},
            ),
          ),
        );
        await _waitForLyrics(tester);
        // Tap the toggle button to switch to Book-Cover view
        final coverToggle = find.byTooltip('Show book cover');
        if (coverToggle.evaluate().isNotEmpty) {
          await tester.tap(coverToggle);
          await _pumpSettled(tester, steps: 12);
        }
        await _captureBoundary(tester, boundaryKey, device, '04_cover');

        // Slide 5: Offline Downloads ready (expand Jude so all 3 books stay visible!)
        audio.setNowPlaying(
          track: philThink,
          current: const Duration(milliseconds: 56400),
          total: const Duration(minutes: 3, seconds: 22),
        );
        await _mount(
          tester,
          boundaryKey: boundaryKey,
          device: device,
          child: const DownloadsScreen(
            key: ValueKey('phone_05'),
            hasFloatingMiniPlayer: false,
          ),
        );
        await tester.tap(find.text('Jude').first);
        await _pumpSettled(tester, steps: 12);
        await _captureBoundary(tester, boundaryKey, device, '05_downloads');
      } else {
        // Tablet Landscape 3-Zone Captures!
        // Slide 1: 3-Zone Library + Live Synced Lyrics ("Think on These Things")
        audio.setNowPlaying(
          track: philThink,
          current: const Duration(milliseconds: 56400),
          total: const Duration(minutes: 3, seconds: 22),
        );
        await _mount(
          tester,
          boundaryKey: boundaryKey,
          device: device,
          child: const AdaptiveShell(key: ValueKey('tab_01')),
        );
        await _waitForLyrics(tester);
        await _captureBoundary(tester, boundaryKey, device, '01_library');

        // Slide 2: Full-Window Theater Mode Lyrics ("Think on These Things")
        await _mount(
          tester,
          boundaryKey: boundaryKey,
          device: device,
          child: Scaffold(
            body: NowPlayingView(
              key: const ValueKey('tab_02'),
              presentation: NowPlayingPresentation.theater,
              onToggleTheater: () {},
            ),
          ),
        );
        await _waitForLyrics(tester);
        await _captureBoundary(tester, boundaryKey, device, '02_theater');

        // Slide 3: 3-Zone Album Detail (1 John) + Live Lyrics ("The Word of Life")
        audio.setNowPlaying(
          track: johnWord,
          current: const Duration(milliseconds: 32000),
          total: const Duration(minutes: 2, seconds: 54),
        );
        await _mount(
          tester,
          boundaryKey: boundaryKey,
          device: device,
          child: const AdaptiveShell(key: ValueKey('tab_03')),
        );
        await _waitForLyrics(tester);
        // Select 1 John in the left sidebar
        await tester.tap(find.text('1 John').first);
        await _pumpSettled(tester, steps: 12);
        await _captureBoundary(tester, boundaryKey, device, '03_album');

        // Slide 4: 3-Zone Book-Cover Now Playing (Jude) + Library
        audio.setNowPlaying(
          track: judeNow,
          current: const Duration(seconds: 45),
          total: const Duration(minutes: 2, seconds: 38),
        );
        await _mount(
          tester,
          boundaryKey: boundaryKey,
          device: device,
          child: const AdaptiveShell(key: ValueKey('tab_04')),
        );
        await _waitForLyrics(tester);
        final coverToggle = find.byTooltip('Show book cover');
        if (coverToggle.evaluate().isNotEmpty) {
          await tester.tap(coverToggle);
          await _pumpSettled(tester, steps: 12);
        }
        await _captureBoundary(tester, boundaryKey, device, '04_cover');

        // Slide 5: 3-Zone Offline Downloads Ready (1 John expanded)
        audio.setNowPlaying(
          track: philThink,
          current: const Duration(milliseconds: 56400),
          total: const Duration(minutes: 3, seconds: 22),
        );
        await _mount(
          tester,
          boundaryKey: boundaryKey,
          device: device,
          child: const AdaptiveShell(key: ValueKey('tab_05')),
        );
        await _waitForLyrics(tester);
        await tester.tap(find.text('Downloads').first);
        await _pumpSettled(tester, steps: 10);
        // Expand 1 John card in Downloads list so tracks show nicely
        await tester.tap(find.text('1 John').last);
        await _pumpSettled(tester, steps: 12);
        await _captureBoundary(tester, boundaryKey, device, '05_downloads');
      }
    });
  }
}
