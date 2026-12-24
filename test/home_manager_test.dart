import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:material_ui/material_ui.dart';
import 'package:scripturesongs/models/catalog_models.dart';
import 'package:scripturesongs/services/api_service.dart';
import 'package:scripturesongs/services/audio_manager.dart';
import 'package:scripturesongs/services/download_manager.dart';
import 'package:scripturesongs/services/lyrics_service.dart';
import 'package:scripturesongs/services/storage_service.dart';
import 'package:scripturesongs/services/user_settings.dart';
import 'package:scripturesongs/ui/home/home_manager.dart';
import 'package:scripturesongs/ui/theme/book_cover_theme.dart';

class _FakeApiService extends ApiService {
  final Catalog _fakeCatalog;
  _FakeApiService(this._fakeCatalog);

  @override
  Future<Catalog> getCatalog() async => _fakeCatalog;

  @override
  Future<Collection?> getCollection(String id) async {
    for (final c in _fakeCatalog.collections) {
      if (c.id == id) return c;
    }
    return null;
  }
}

class _FakeAudioManager implements AudioManager {
  @override
  final currentSongNotifier = ValueNotifier<MediaItem?>(null);
  @override
  final isFirstSongNotifier = ValueNotifier<bool>(true);
  @override
  final isLastSongNotifier = ValueNotifier<bool>(true);
  @override
  final playButtonNotifier = ValueNotifier<ButtonState>(ButtonState.paused);
  @override
  final loopModeNotifier = ValueNotifier<LoopMode>(LoopMode.off);
  @override
  final progressNotifier = ValueNotifier<ProgressBarState>(
    ProgressBarState(
      current: Duration.zero,
      buffered: Duration.zero,
      total: Duration.zero,
    ),
  );

  bool throwOnSetPlaylist = false;
  int stopCalls = 0;

  @override
  void stop() {
    stopCalls++;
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
  int getIndexForTrackId(String trackId) => -1;
  @override
  Future<void> setPlaylist(
    List<Track> tracks,
    List<String> filePaths, {
    String? initialTrackId,
    Duration? initialPosition,
  }) async {
    if (throwOnSetPlaylist) {
      throw Exception('Simulated audio load failure');
    }
  }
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

class _FakeStorageService extends StorageService {
  final File? fileOverride;
  _FakeStorageService({this.fileOverride});

  @override
  Future<File> getFileForVersion(String versionId) async =>
      fileOverride ?? super.getFileForVersion(versionId);
}

class _FakeUserSettings extends UserSettings {
  List<String> favs = [];
  Map<String, dynamic>? playbackState;
  @override
  Future<List<String>> getFavoriteSongIds() async => favs;
  @override
  Future<void> setFavoriteSongIds(List<String> ids) async => favs = ids;
  @override
  Future<Map<String, dynamic>?> getPlaybackState() async => playbackState;
  @override
  Future<void> savePlaybackState(
    String collectionId,
    String trackId,
    Duration position,
  ) async {}
}

class _FakeAssetBundle extends AssetBundle {
  final Map<String, String> assets;
  _FakeAssetBundle(this.assets);

  @override
  Future<ByteData> load(String key) async {
    final value = assets[key];
    if (value == null) throw FlutterError('Asset not found: $key');
    final bytes = utf8.encode(value);
    return ByteData.sublistView(Uint8List.fromList(bytes));
  }

  @override
  Future<T> loadStructuredData<T>(
    String key,
    Future<T> Function(String value) parser,
  ) async => parser(await loadString(key));
}

void main() {
  test(
    'HomeManager decouples browsing lookups from playing queue and resolves parent palette',
    () async {
      final catalog = Catalog(
        collections: [
          Collection(
            id: 'philippians',
            title: 'Philippians',
            tracks: [
              Track(
                id: 'p1',
                title: 'Grace and peace',
                reference: 'Phil 1:1-2',
                versions: [Version(id: 'p1_v1', url: 'https://example.com/1')],
              ),
            ],
          ),
          Collection(
            id: 'jude',
            title: 'Jude',
            tracks: [
              Track(
                id: 'j1',
                title: 'Mercy, peace, and love',
                reference: 'Jude 1-2',
                versions: [Version(id: 'j1_v1', url: 'https://example.com/2')],
              ),
            ],
          ),
        ],
      );

      final fakeAudio = _FakeAudioManager();
      final manager = HomeManager(
        apiService: _FakeApiService(catalog),
        audioManager: fakeAudio,
        downloadManager: _FakeDownloadManager(),
        storageService: _FakeStorageService(),
        userSettings: _FakeUserSettings(),
      );

      await manager.init();
      expect(manager.playingCollectionId.value, 'philippians');

      // Simulate active playback of a Philippians track
      fakeAudio.currentSongNotifier.value = const MediaItem(
        id: 'p1',
        title: 'Grace and peace',
        artist: 'Phil 1:1-2',
      );
      fakeAudio.playButtonNotifier.value = ButtonState.playing;

      // Browsing Jude or Favorites must NEVER stop or disturb AudioManager
      final judeTracks = manager.tracksForCollectionId('jude');
      final favTracks = manager.tracksForCollectionId(
        BookCoverTheme.favoritesCollectionId,
      );
      expect(judeTracks.length, 1);
      expect(favTracks, isEmpty);
      expect(fakeAudio.stopCalls, 0);
      expect(manager.playingCollectionId.value, 'philippians');
      expect(fakeAudio.playButtonNotifier.value, ButtonState.playing);

      // Even when playing from Favorites, palette resolves to the owning book
      manager.toggleFavorite(catalog.collections.last.tracks.first);
      fakeAudio.currentSongNotifier.value = const MediaItem(
        id: 'j1',
        title: 'Mercy, peace, and love',
        artist: 'Jude 1-2',
      );
      expect(
        manager.paletteForPlaying().motif,
        BookCoverTheme.forCollectionId('jude').motif,
      );
      expect(
        manager.paletteForPlaying().primary,
        BookCoverTheme.forCollectionId('jude').primary,
      );

      manager.dispose();
    },
  );

  test('LyricsService caches hits and returns null cleanly when missing', () async {
    final bundle = _FakeAssetBundle({
      'assets/lyrics/ok_v1.json': json.encode({
        'versionId': 'ok_v1',
        'trackId': 'ok',
        'reference': 'Jude 1',
        'lines': [
          {'startMs': 1000, 'endMs': 3000, 'text': 'Jude, a servant'},
        ],
      }),
    });
    final service = LyricsService(bundle: bundle);

    final loaded = await service.getLyricsForVersion('ok_v1');
    expect(loaded, isNotNull);
    expect(loaded!.lines.length, 1);
    expect(await service.hasLyricsForVersion('ok_v1'), isTrue);

    final missing = await service.getLyricsForVersion('missing_v1');
    expect(missing, isNull);
    expect(await service.hasLyricsForVersion('missing_v1'), isFalse);
  });

  test(
    'HomeManager falls back to first collection when saved collectionId is missing',
    () async {
      final catalog = Catalog(
        collections: [
          Collection(
            id: 'philippians',
            title: 'Philippians',
            tracks: [
              Track(
                id: 'p1',
                title: 'Grace and peace',
                reference: 'Phil 1:1-2',
                versions: [Version(id: 'p1_v1', url: 'https://example.com/1')],
              ),
            ],
          ),
        ],
      );

      final fakeSettings = _FakeUserSettings()
        ..playbackState = {
          'collectionId': 'deleted_collection',
          'trackId': 'old_track',
          'position': const Duration(seconds: 12),
        };
      final manager = HomeManager(
        apiService: _FakeApiService(catalog),
        audioManager: _FakeAudioManager(),
        downloadManager: _FakeDownloadManager(),
        storageService: _FakeStorageService(),
        userSettings: fakeSettings,
      );

      await manager.init();
      expect(manager.playingCollectionId.value, 'philippians');
      expect(manager.playingTracks.value.length, 1);

      manager.dispose();
    },
  );

  test(
    'HomeManager.init completes when setPlaylist throws during restore',
    () async {
      final tempDir = await Directory.systemTemp.createTemp('ss_test_');
      final tempFile = File('${tempDir.path}/p1_v1.mp3')
        ..writeAsBytesSync([1, 2, 3]);
      addTearDown(() => tempDir.delete(recursive: true));

      final catalog = Catalog(
        collections: [
          Collection(
            id: 'philippians',
            title: 'Philippians',
            tracks: [
              Track(
                id: 'p1',
                title: 'Grace and peace',
                reference: 'Phil 1:1-2',
                versions: [Version(id: 'p1_v1', url: 'https://example.com/1')],
              ),
            ],
          ),
        ],
      );

      final fakeAudio = _FakeAudioManager()..throwOnSetPlaylist = true;
      final fakeDownloads = _FakeDownloadManager()
        ..trackStatuses.value = {'p1': TrackStatus.downloaded};
      final manager = HomeManager(
        apiService: _FakeApiService(catalog),
        audioManager: fakeAudio,
        downloadManager: fakeDownloads,
        storageService: _FakeStorageService(fileOverride: tempFile),
        userSettings: _FakeUserSettings(),
      );

      await manager.init();
      expect(manager.playingCollectionId.value, 'philippians');
      expect(manager.collectionsNotifier.value.length, 1);

      manager.dispose();
    },
  );
}
