import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:material_ui/material_ui.dart';
import 'package:scripturesongs/models/catalog_models.dart';
import 'package:scripturesongs/services/api_service.dart';
import 'package:scripturesongs/services/audio_manager.dart';
import 'package:scripturesongs/services/bsb_launcher.dart';
import 'package:scripturesongs/services/download_manager.dart';
import 'package:scripturesongs/services/lyrics_service.dart';
import 'package:scripturesongs/services/storage_service.dart';
import 'package:scripturesongs/services/user_settings.dart';
import 'package:scripturesongs/services/wakelock_service.dart';
import 'package:scripturesongs/ui/home/home_manager.dart';
import 'package:scripturesongs/ui/player/now_playing_view.dart';
import 'package:scripturesongs/ui/theme/app_theme.dart';
import 'package:url_launcher/url_launcher.dart';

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
  _FakeAudioManager(MediaItem initialItem)
    : currentSongNotifier = ValueNotifier<MediaItem?>(initialItem);

  int pauseCalls = 0;
  int stopCalls = 0;

  @override
  final ValueNotifier<MediaItem?> currentSongNotifier;
  @override
  final isFirstSongNotifier = ValueNotifier<bool>(true);
  @override
  final isLastSongNotifier = ValueNotifier<bool>(false);
  @override
  final playButtonNotifier = ValueNotifier<ButtonState>(ButtonState.playing);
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
  void stop() => stopCalls++;
  @override
  void play() {}
  @override
  void pause() => pauseCalls++;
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
  Future<ThemeMode> getThemeMode() async => ThemeMode.dark;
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
  group('BibleReference.tryParse and URI builders', () {
    test('parses every track in assets/catalog.json', () {
      final raw = File('assets/catalog.json').readAsStringSync();
      final catalog = Catalog.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );

      final parsedByRef = <String, Uri>{};
      for (final collection in catalog.collections) {
        for (final track in collection.tracks) {
          final parsed = BibleReference.tryParse(track.reference);
          expect(
            parsed,
            isNotNull,
            reason: 'Expected to parse "${track.reference}" (${track.id})',
          );
          final uri = BsbLauncher.buildDeepLinkUri(parsed!);
          expect(uri.scheme, 'bsb');
          expect(uri.host, 'bible');
          parsedByRef[track.reference] = uri;
        }
      }

      expect(
        parsedByRef['Philippians 1:1-2'].toString(),
        'bsb://bible/50/1/1',
      );
      expect(
        parsedByRef['Philippians 4:21-23'].toString(),
        'bsb://bible/50/4/21',
      );
      expect(
        parsedByRef['1 John 2:24-29'].toString(),
        'bsb://bible/62/2/24',
      );
      expect(parsedByRef['Jude 1-2'].toString(), 'bsb://bible/65/1/1');
      expect(parsedByRef['Jude 24-25'].toString(), 'bsb://bible/65/1/24');
    });

    test('parses edge cases and builds expected URIs', () {
      final psalm23 = BibleReference.tryParse('Psalm 23')!;
      expect(psalm23, const BibleReference(bookId: 19, chapter: 23));
      expect(
        BsbLauncher.buildDeepLinkUri(psalm23).toString(),
        'bsb://bible/19/23',
      );
      expect(
        BsbLauncher.buildWebFallbackUri(psalm23).toString(),
        'https://biblehub.com/bsb/psalms/23.htm',
      );

      final songOfSongs = BibleReference.tryParse('Song of Songs 2:1-4')!;
      final songOfSolomon = BibleReference.tryParse('Song of Solomon 2:1-4')!;
      expect(songOfSongs, const BibleReference(bookId: 22, chapter: 2, verse: 1));
      expect(songOfSolomon, songOfSongs);
      expect(
        BsbLauncher.buildDeepLinkUri(songOfSongs).toString(),
        'bsb://bible/22/2/1',
      );
      expect(
        BsbLauncher.buildWebFallbackUri(songOfSongs).toString(),
        'https://biblehub.com/bsb/song_of_solomon/2.htm',
      );

      final philemon = BibleReference.tryParse('Philemon 4-7')!;
      expect(philemon, const BibleReference(bookId: 57, chapter: 1, verse: 4));
      expect(
        BsbLauncher.buildDeepLinkUri(philemon).toString(),
        'bsb://bible/57/1/4',
      );

      final judeExplicit = BibleReference.tryParse('Jude 1:1-2')!;
      expect(
        judeExplicit,
        const BibleReference(bookId: 65, chapter: 1, verse: 1),
      );

      final crossChapter = BibleReference.tryParse('Luke 23:50–24:12')!;
      expect(
        crossChapter,
        const BibleReference(bookId: 42, chapter: 23, verse: 50),
      );
      expect(
        BsbLauncher.buildDeepLinkUri(crossChapter).toString(),
        'bsb://bible/42/23/50',
      );

      final emDash = BibleReference.tryParse('Philippians 2:5—11')!;
      expect(emDash, const BibleReference(bookId: 50, chapter: 2, verse: 5));
      expect(
        BsbLauncher.buildDeepLinkUri(emDash).toString(),
        'bsb://bible/50/2/5',
      );
    });

    test('returns null for invalid references', () {
      for (final invalid in [
        '',
        'Intro',
        'Philippians 5:1',
        'Jude 2:1',
        'Genesis 0:1',
        'Hezekiah 1:1',
      ]) {
        expect(
          BibleReference.tryParse(invalid),
          isNull,
          reason: 'Expected "$invalid" to return null',
        );
      }
    });
  });

  group('BsbLauncher.launchReference fallback matrix', () {
    const sampleRef = BibleReference(bookId: 50, chapter: 1, verse: 1);

    for (final platform in [
      TargetPlatform.android,
      TargetPlatform.iOS,
      TargetPlatform.macOS,
    ]) {
      test('launches deep link directly when installed on $platform', () async {
        final canLaunchCalls = <Uri>[];
        final launchCalls = <(Uri, LaunchMode)>[];

        final result = await BsbLauncher.launchReference(
          sampleRef,
          platform: platform,
          isWeb: false,
          canLaunch: (uri) async {
            canLaunchCalls.add(uri);
            return uri.scheme == 'bsb';
          },
          launch: (uri, {mode = LaunchMode.platformDefault}) async {
            launchCalls.add((uri, mode));
            return true;
          },
        );

        expect(result, isTrue);
        expect(canLaunchCalls, [Uri.parse('bsb://bible/50/1/1')]);
        expect(launchCalls, [
          (Uri.parse('bsb://bible/50/1/1'), LaunchMode.externalApplication),
        ]);
      });
    }

    test('Android falls back to market:// then Play Store web URL', () async {
      final canLaunchCalls = <Uri>[];
      final launchCalls = <(Uri, LaunchMode)>[];

      final result = await BsbLauncher.launchReference(
        sampleRef,
        platform: TargetPlatform.android,
        isWeb: false,
        canLaunch: (uri) async {
          canLaunchCalls.add(uri);
          return uri.scheme == 'https';
        },
        launch: (uri, {mode = LaunchMode.platformDefault}) async {
          launchCalls.add((uri, mode));
          return true;
        },
      );

      expect(result, isTrue);
      expect(canLaunchCalls, [
        Uri.parse('bsb://bible/50/1/1'),
        Uri.parse('market://details?id=dev.ethnos.bsb'),
        Uri.parse('https://play.google.com/store/apps/details?id=dev.ethnos.bsb'),
      ]);
      expect(launchCalls, [
        (
          Uri.parse(
            'https://play.google.com/store/apps/details?id=dev.ethnos.bsb',
          ),
          LaunchMode.externalApplication,
        ),
      ]);
    });

    test('iOS falls back to App Store URL when BSB is not installed', () async {
      final canLaunchCalls = <Uri>[];
      final launchCalls = <(Uri, LaunchMode)>[];

      final result = await BsbLauncher.launchReference(
        sampleRef,
        platform: TargetPlatform.iOS,
        isWeb: false,
        canLaunch: (uri) async {
          canLaunchCalls.add(uri);
          return uri.scheme == 'https';
        },
        launch: (uri, {mode = LaunchMode.platformDefault}) async {
          launchCalls.add((uri, mode));
          return true;
        },
      );

      expect(result, isTrue);
      expect(canLaunchCalls, [
        Uri.parse('bsb://bible/50/1/1'),
        Uri.parse('https://apps.apple.com/app/id6740620392'),
      ]);
      expect(launchCalls, [
        (
          Uri.parse('https://apps.apple.com/app/id6740620392'),
          LaunchMode.externalApplication,
        ),
      ]);
    });

    test('macOS falls back to Bible Hub BSB chapter URL', () async {
      final canLaunchCalls = <Uri>[];
      final launchCalls = <(Uri, LaunchMode)>[];

      final result = await BsbLauncher.launchReference(
        sampleRef,
        platform: TargetPlatform.macOS,
        isWeb: false,
        canLaunch: (uri) async {
          canLaunchCalls.add(uri);
          return uri.scheme == 'https';
        },
        launch: (uri, {mode = LaunchMode.platformDefault}) async {
          launchCalls.add((uri, mode));
          return true;
        },
      );

      expect(result, isTrue);
      expect(canLaunchCalls, [
        Uri.parse('bsb://bible/50/1/1'),
        Uri.parse('https://biblehub.com/bsb/philippians/1.htm'),
      ]);
      expect(launchCalls, [
        (
          Uri.parse('https://biblehub.com/bsb/philippians/1.htm'),
          LaunchMode.externalApplication,
        ),
      ]);
    });

    test('web skips bsb:// and opens Bible Hub BSB chapter URL', () async {
      final canLaunchCalls = <Uri>[];
      final launchCalls = <(Uri, LaunchMode)>[];

      final result = await BsbLauncher.launchReference(
        sampleRef,
        platform: TargetPlatform.macOS,
        isWeb: true,
        canLaunch: (uri) async {
          canLaunchCalls.add(uri);
          return true;
        },
        launch: (uri, {mode = LaunchMode.platformDefault}) async {
          launchCalls.add((uri, mode));
          return true;
        },
      );

      expect(result, isTrue);
      expect(canLaunchCalls, [
        Uri.parse('https://biblehub.com/bsb/philippians/1.htm'),
      ]);
      expect(launchCalls, [
        (
          Uri.parse('https://biblehub.com/bsb/philippians/1.htm'),
          LaunchMode.externalApplication,
        ),
      ]);
    });

    test('returns false when all launch attempts fail', () async {
      final result = await BsbLauncher.launchReference(
        sampleRef,
        platform: TargetPlatform.android,
        isWeb: false,
        canLaunch: (_) async => false,
        launch: (_, {mode = LaunchMode.platformDefault}) async => false,
      );

      expect(result, isFalse);
    });
  });

  group('NowPlayingView vertical action rail', () {
    late _FakeAudioManager audioManager;

    Future<void> setupDeps({
      required String trackId,
      required String title,
      required String reference,
    }) async {
      final getIt = GetIt.instance;
      await getIt.reset();

      final catalog = Catalog(
        collections: [
          Collection(
            id: 'philippians',
            title: 'Philippians',
            subtitle: 'Epistle of Joy',
            accentHex: '#7D3238',
            motif: 'arch',
            tracks: [
              Track(
                id: trackId,
                title: title,
                reference: reference,
                versions: [
                  Version(id: '${trackId}_v1', url: 'https://example.com/a'),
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
      final lyrics = LyricsService();
      audioManager = _FakeAudioManager(
        MediaItem(id: trackId, title: title, artist: reference),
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
      getIt.registerSingleton<WakelockService>(
        WakelockService(setEnabled: (_) async {}),
      );
    }

    tearDown(() async {
      await GetIt.instance.reset();
    });

    for (final presentation in NowPlayingPresentation.values) {
      testWidgets(
        'renders lyrics, favorite, and BSB icons stacked vertically in $presentation',
        (tester) async {
          await setupDeps(
            trackId: 'phil_1_grace_peace',
            title: 'Grace and Peace to You',
            reference: 'Philippians 1:1-2',
          );

          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.dark(),
              home: Scaffold(
                body: NowPlayingView(
                  presentation: presentation,
                  onCollapse: () {},
                  onToggleTheater: () {},
                  onOpenInBsb: (_) async => true,
                ),
              ),
            ),
          );
          await tester.pump();

          final lyricsFinder = find.byWidgetPredicate(
            (w) =>
                w is Icon &&
                (w.icon == Icons.lyrics_outlined ||
                    w.icon == Icons.lyrics_rounded),
          );
          final favFinder = find.byIcon(Icons.favorite_border_rounded);
          final bsbFinder = find.byIcon(Icons.menu_book_rounded);

          expect(lyricsFinder, findsOneWidget);
          expect(favFinder, findsOneWidget);
          expect(bsbFinder, findsOneWidget);

          final lyricsCenter = tester.getCenter(lyricsFinder);
          final favCenter = tester.getCenter(favFinder);
          final bsbCenter = tester.getCenter(bsbFinder);

          expect(lyricsCenter.dy, lessThan(favCenter.dy));
          expect(favCenter.dy, lessThan(bsbCenter.dy));
          expect((lyricsCenter.dx - favCenter.dx).abs(), lessThanOrEqualTo(1));
          expect((favCenter.dx - bsbCenter.dx).abs(), lessThanOrEqualTo(1));
        },
      );
    }

    testWidgets(
      'tapping BSB icon invokes callback without pausing or stopping audio',
      (tester) async {
        await setupDeps(
          trackId: 'phil_1_grace_peace',
          title: 'Grace and Peace to You',
          reference: 'Philippians 1:1-2',
        );

        BibleReference? openedRef;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark(),
            home: Scaffold(
              body: NowPlayingView(
                presentation: NowPlayingPresentation.modal,
                onCollapse: () {},
                onOpenInBsb: (ref) async {
                  openedRef = ref;
                  return true;
                },
              ),
            ),
          ),
        );
        await tester.pump();

        await tester.tap(find.byIcon(Icons.menu_book_rounded));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(
          openedRef,
          const BibleReference(bookId: 50, chapter: 1, verse: 1),
        );
        expect(audioManager.pauseCalls, 0);
        expect(audioManager.stopCalls, 0);
      },
    );

    testWidgets('shows SnackBar when opening BSB fails', (tester) async {
      await setupDeps(
        trackId: 'phil_1_grace_peace',
        title: 'Grace and Peace to You',
        reference: 'Philippians 1:1-2',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: NowPlayingView(
              presentation: NowPlayingPresentation.modal,
              onCollapse: () {},
              onOpenInBsb: (_) async => false,
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byIcon(Icons.menu_book_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Could not open passage in BSB.'), findsOneWidget);
    });

    testWidgets('hides BSB icon for unparseable track references', (
      tester,
    ) async {
      await setupDeps(
        trackId: 'interlude_1',
        title: 'Instrumental Interlude',
        reference: 'Interlude',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: NowPlayingView(
              presentation: NowPlayingPresentation.modal,
              onCollapse: () {},
              onOpenInBsb: (_) async => true,
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byIcon(Icons.lyrics_outlined), findsOneWidget);
      expect(find.byIcon(Icons.favorite_border_rounded), findsOneWidget);
      expect(find.byIcon(Icons.menu_book_rounded), findsNothing);
    });
  });
}
