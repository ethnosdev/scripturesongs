import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:material_ui/material_ui.dart';
import 'package:scripturesongs/models/catalog_models.dart';
import 'package:scripturesongs/models/lyrics_models.dart';
import 'package:scripturesongs/services/api_service.dart';
import 'package:scripturesongs/services/audio_manager.dart';
import 'package:scripturesongs/services/download_manager.dart';
import 'package:scripturesongs/services/lyrics_service.dart';
import 'package:scripturesongs/services/storage_service.dart';
import 'package:scripturesongs/services/user_settings.dart';
import 'package:scripturesongs/services/wakelock_service.dart';
import 'package:scripturesongs/ui/home/home_manager.dart';
import 'package:scripturesongs/ui/player/now_playing_view.dart';
import 'package:scripturesongs/ui/theme/app_theme.dart';

class _FakeApiService extends ApiService {
  final Catalog _catalog;
  _FakeApiService(this._catalog);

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

class _FakeAudioManager implements AudioManager {
  _FakeAudioManager(MediaItem? initialItem, {ButtonState initialState = ButtonState.paused})
    : currentSongNotifier = ValueNotifier<MediaItem?>(initialItem),
      playButtonNotifier = ValueNotifier<ButtonState>(initialState);

  @override
  final ValueNotifier<MediaItem?> currentSongNotifier;
  @override
  final ValueNotifier<bool> isFirstSongNotifier = ValueNotifier<bool>(true);
  @override
  final ValueNotifier<bool> isLastSongNotifier = ValueNotifier<bool>(true);
  @override
  final ValueNotifier<ButtonState> playButtonNotifier;
  @override
  final ValueNotifier<LoopMode> loopModeNotifier = ValueNotifier<LoopMode>(
    LoopMode.off,
  );
  @override
  final ValueNotifier<ProgressBarState> progressNotifier =
      ValueNotifier<ProgressBarState>(
        ProgressBarState(
          current: Duration.zero,
          buffered: Duration.zero,
          total: const Duration(minutes: 2),
        ),
      );

  @override
  void stop() {
    playButtonNotifier.value = ButtonState.paused;
    currentSongNotifier.value = null;
  }

  @override
  void play() => playButtonNotifier.value = ButtonState.playing;
  @override
  void pause() => playButtonNotifier.value = ButtonState.paused;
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
  Future<List<String>> getFavoriteSongIds() async => [];
  @override
  Future<Map<String, dynamic>?> getPlaybackState() async => null;
}

class _FakeLyricsService extends LyricsService {
  final Map<String, SyncedLyrics?> byVersion;
  _FakeLyricsService(this.byVersion);

  @override
  Future<SyncedLyrics?> getLyricsForVersion(String versionId) async =>
      byVersion[versionId];
}

void main() {
  group('WakelockService', () {
    test('acquires and releases on single holder', () async {
      final calls = <bool>[];
      final service = WakelockService(
        setEnabled: (enabled) async => calls.add(enabled),
      );
      final holder = Object();

      expect(service.isHeld, isFalse);
      service.acquire(holder);
      service.acquire(holder); // idempotent
      expect(service.isHeld, isTrue);

      service.release(holder);
      service.release(holder); // idempotent
      expect(service.isHeld, isFalse);

      await pumpEventQueue();
      expect(calls, [true, false]);
    });

    test('stays held until last overlapping holder releases', () async {
      final calls = <bool>[];
      final service = WakelockService(
        setEnabled: (enabled) async => calls.add(enabled),
      );
      final a = Object();
      final b = Object();

      service.acquire(a);
      service.acquire(b);
      service.release(a);
      expect(service.isHeld, isTrue);

      service.release(b);
      expect(service.isHeld, isFalse);

      await pumpEventQueue();
      expect(calls, [true, false]);
    });

    test('serializes rapid toggles in order', () async {
      final calls = <bool>[];
      final firstCallCompleter = Completer<void>();
      var callCount = 0;
      final service = WakelockService(
        setEnabled: (enabled) async {
          callCount++;
          calls.add(enabled);
          if (callCount == 1) {
            await firstCallCompleter.future;
          }
        },
      );
      final holder = Object();

      service.acquire(holder);
      service.release(holder);
      firstCallCompleter.complete();
      await pumpEventQueue();

      expect(calls, [true, false]);
      expect(service.isHeld, isFalse);
    });

    test('catches platform errors and recovers on next transition', () async {
      final calls = <bool>[];
      var shouldThrow = true;
      final service = WakelockService(
        setEnabled: (enabled) async {
          calls.add(enabled);
          if (shouldThrow) {
            throw Exception('platform error');
          }
        },
      );
      final holder = Object();

      service.acquire(holder);
      await pumpEventQueue();
      expect(calls, [true]);

      shouldThrow = false;
      service.release(holder);
      service.acquire(holder);
      await pumpEventQueue();
      expect(calls, [true, true]);
      expect(service.isHeld, isTrue);
    });
  });

  group('NowPlayingView wakelock behavior', () {
    late _FakeAudioManager audioManager;
    late WakelockService wakelockService;
    late List<bool> wakelockCalls;

    const lyricsTrackId = 'track_with_lyrics';
    const noLyricsTrackId = 'track_without_lyrics';

    Future<void> setupDeps({
      required String initialTrackId,
      ButtonState initialState = ButtonState.playing,
    }) async {
      final getIt = GetIt.instance;
      await getIt.reset();

      final catalog = Catalog(
        collections: [
          Collection(
            id: 'psalms',
            title: 'Psalms',
            subtitle: 'Songs',
            accentHex: '#335577',
            motif: 'arch',
            tracks: [
              Track(
                id: lyricsTrackId,
                title: 'With Lyrics',
                reference: 'Psalm 1:1',
                versions: [
                  Version(id: '${lyricsTrackId}_v1', url: 'https://example.com/1'),
                ],
              ),
              Track(
                id: noLyricsTrackId,
                title: 'No Lyrics',
                reference: 'Psalm 1:2',
                versions: [
                  Version(
                    id: '${noLyricsTrackId}_v1',
                    url: 'https://example.com/2',
                  ),
                ],
              ),
            ],
          ),
        ],
      );

      final api = _FakeApiService(catalog);
      final storage = StorageService();
      final settings = _FakeUserSettings();
      final downloads = _FakeDownloadManager();
      final lyrics = _FakeLyricsService({
        '${lyricsTrackId}_v1': const SyncedLyrics(
          versionId: '${lyricsTrackId}_v1',
          trackId: lyricsTrackId,
          reference: 'Psalm 1:1',
          lines: [LyricLine(startMs: 0, text: 'Blessed is the one')],
        ),
        '${noLyricsTrackId}_v1': null,
      });
      audioManager = _FakeAudioManager(
        MediaItem(id: initialTrackId, title: 'Track', artist: 'Psalm 1'),
        initialState: initialState,
      );
      wakelockCalls = [];
      wakelockService = WakelockService(
        setEnabled: (enabled) async => wakelockCalls.add(enabled),
      );

      final home = HomeManager(
        apiService: api,
        audioManager: audioManager,
        downloadManager: downloads,
        storageService: storage,
        userSettings: settings,
      );
      await home.init();

      getIt.registerSingleton<ApiService>(api);
      getIt.registerSingleton<StorageService>(storage);
      getIt.registerSingleton<UserSettings>(settings);
      getIt.registerSingleton<DownloadManager>(downloads);
      getIt.registerSingleton<AudioManager>(audioManager);
      getIt.registerSingleton<LyricsService>(lyrics);
      getIt.registerSingleton<HomeManager>(home);
      getIt.registerSingleton<WakelockService>(wakelockService);
    }

    tearDown(() async {
      await GetIt.instance.reset();
    });

    Widget wrap(NowPlayingPresentation presentation) {
      return MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: NowPlayingView(
            presentation: presentation,
            onCollapse: () {},
            onToggleTheater: () {},
          ),
        ),
      );
    }

    testWidgets(
      'modal holds wakelock while playing lyrics, releases on pause/loading/cover/dispose',
      (tester) async {
        await setupDeps(initialTrackId: lyricsTrackId);

        await tester.pumpWidget(wrap(NowPlayingPresentation.modal));
        await tester.pumpAndSettle();
        expect(wakelockService.isHeld, isTrue);

        // Pause releases.
        audioManager.playButtonNotifier.value = ButtonState.paused;
        await tester.pump();
        expect(wakelockService.isHeld, isFalse);

        // Loading does not hold.
        audioManager.playButtonNotifier.value = ButtonState.loading;
        await tester.pump();
        expect(wakelockService.isHeld, isFalse);

        // Resuming playback re-acquires.
        audioManager.playButtonNotifier.value = ButtonState.playing;
        await tester.pump();
        expect(wakelockService.isHeld, isTrue);

        // Switching to cover mode releases.
        await tester.tap(find.byTooltip('Show book cover'));
        await tester.pumpAndSettle();
        expect(wakelockService.isHeld, isFalse);

        // Switching back to lyrics re-acquires.
        await tester.tap(find.byTooltip('Show synced lyrics'));
        await tester.pumpAndSettle();
        expect(wakelockService.isHeld, isTrue);

        // Disposing releases.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(wakelockService.isHeld, isFalse);
      },
    );

    testWidgets('theater holds wakelock; panel does not; presentation change updates hold', (
      tester,
    ) async {
      await setupDeps(initialTrackId: lyricsTrackId);

      await tester.pumpWidget(wrap(NowPlayingPresentation.panel));
      await tester.pumpAndSettle();
      expect(wakelockService.isHeld, isFalse);
      expect(wakelockCalls, isEmpty);

      await tester.pumpWidget(wrap(NowPlayingPresentation.theater));
      await tester.pumpAndSettle();
      expect(wakelockService.isHeld, isTrue);

      await tester.pumpWidget(wrap(NowPlayingPresentation.panel));
      await tester.pumpAndSettle();
      expect(wakelockService.isHeld, isFalse);
    });

    testWidgets('does not hold wakelock when track has no lyrics', (
      tester,
    ) async {
      await setupDeps(initialTrackId: noLyricsTrackId);

      await tester.pumpWidget(wrap(NowPlayingPresentation.modal));
      await tester.pumpAndSettle();
      expect(wakelockService.isHeld, isFalse);
      expect(wakelockCalls, isEmpty);

      // Switching to a track with lyrics acquires.
      audioManager.currentSongNotifier.value = const MediaItem(
        id: lyricsTrackId,
        title: 'With Lyrics',
        artist: 'Psalm 1:1',
      );
      await tester.pumpAndSettle();
      expect(wakelockService.isHeld, isTrue);

      // Switching back to a track without lyrics releases.
      audioManager.currentSongNotifier.value = const MediaItem(
        id: noLyricsTrackId,
        title: 'No Lyrics',
        artist: 'Psalm 1:2',
      );
      await tester.pumpAndSettle();
      expect(wakelockService.isHeld, isFalse);
    });

    testWidgets('releases wakelock when app leaves foreground and re-acquires on resume', (
      tester,
    ) async {
      await setupDeps(initialTrackId: lyricsTrackId);

      await tester.pumpWidget(wrap(NowPlayingPresentation.modal));
      await tester.pumpAndSettle();
      expect(wakelockService.isHeld, isTrue);

      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.detached,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
        await tester.pump();
        expect(wakelockService.isHeld, isFalse, reason: 'Expected release on $state');

        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pump();
        expect(wakelockService.isHeld, isTrue, reason: 'Expected acquire on resumed after $state');
      }
    });
  });
}
