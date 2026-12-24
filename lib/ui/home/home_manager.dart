import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:scripturesongs/models/catalog_models.dart';
import 'package:scripturesongs/services/api_service.dart';
import 'package:scripturesongs/services/audio_manager.dart';
import 'package:scripturesongs/services/download_manager.dart';
import 'package:scripturesongs/services/service_locator.dart';
import 'package:scripturesongs/services/storage_service.dart';
import 'package:scripturesongs/services/user_settings.dart';
import 'package:scripturesongs/ui/theme/book_cover_theme.dart';
import 'package:share_plus/share_plus.dart';

class HomeManager {
  final ApiService _apiService;
  final AudioManager _audioManager;
  final DownloadManager _downloadManager;
  final StorageService _storageService;
  final UserSettings _userSettings;

  // Catalog cache for instant browsing & palette lookups
  final ValueNotifier<List<Collection>> collectionsNotifier = ValueNotifier([]);
  final Map<String, Collection> _trackToCollection = {};

  // Active PLAYING queue state (completely decoupled from whichever album the user browses)
  final ValueNotifier<String> playingCollectionId = ValueNotifier('');
  final ValueNotifier<List<Track>> playingTracks = ValueNotifier([]);
  final ValueNotifier<Collection?> playingCollectionNotifier = ValueNotifier(
    null,
  );
  final ValueNotifier<Track?> playingTrackNotifier = ValueNotifier(null);

  // Favorites
  final List<Track> _favorites = [];
  final ValueNotifier<List<Track>> favoritesNotifier = ValueNotifier([]);

  // Audio Progress mirror
  final ValueNotifier<ProgressBarState> progressNotifier = ValueNotifier(
    ProgressBarState(
      current: Duration.zero,
      buffered: Duration.zero,
      total: Duration.zero,
    ),
  );

  // Track which collection the user is currently downloading as an album
  final ValueNotifier<String?> activeAlbumDownloadId = ValueNotifier(null);

  Map<String, TrackStatus> _lastStatuses = {};
  Completer<void>? _syncCompleter;

  // State restoration variables
  String? _initialTrackIdToRestore;
  Duration? _initialPositionToRestore;

  HomeManager({
    ApiService? apiService,
    AudioManager? audioManager,
    DownloadManager? downloadManager,
    StorageService? storageService,
    UserSettings? userSettings,
  }) : _apiService = apiService ?? getIt<ApiService>(),
       _audioManager = audioManager ?? getIt<AudioManager>(),
       _downloadManager = downloadManager ?? getIt<DownloadManager>(),
       _storageService = storageService ?? getIt<StorageService>(),
       _userSettings = userSettings ?? getIt<UserSettings>() {
    _audioManager.progressNotifier.addListener(_onProgressChanged);
    _audioManager.currentSongNotifier.addListener(_onCurrentSongChanged);
    _downloadManager.trackStatuses.addListener(_onTrackStatusesChanged);
    _audioManager.playButtonNotifier.addListener(_onPlayButtonChanged);
  }

  void _onProgressChanged() {
    progressNotifier.value = _audioManager.progressNotifier.value;
  }

  void _onCurrentSongChanged() {
    final item = _audioManager.currentSongNotifier.value;
    if (item == null) {
      playingTrackNotifier.value = null;
      return;
    }
    final track = findTrackById(item.id);
    playingTrackNotifier.value = track;
    if (track != null) {
      // Always resolve the track's true parent collection so Favorites playback
      // still renders the owning book cover palette and ambient gradient.
      final owner = _trackToCollection[track.id];
      if (owner != null) {
        playingCollectionNotifier.value = owner;
      }
    }
  }

  void _onPlayButtonChanged() {
    if (_audioManager.playButtonNotifier.value == ButtonState.paused) {
      saveCurrentState();
    }
  }

  Future<void> init() async {
    final catalog = await _apiService.getCatalog();
    collectionsNotifier.value = catalog.collections;
    _trackToCollection.clear();
    for (final collection in catalog.collections) {
      for (final track in collection.tracks) {
        _trackToCollection[track.id] = collection;
      }
    }

    await _initFavorites();

    final state = await _userSettings.getPlaybackState();
    if (state != null) {
      final restoredCollectionId = state['collectionId'] as String;
      final isValidCollection =
          restoredCollectionId == BookCoverTheme.favoritesCollectionId ||
          findCollectionById(restoredCollectionId) != null;
      if (isValidCollection) {
        _initialTrackIdToRestore = state['trackId'] as String?;
        _initialPositionToRestore = state['position'] as Duration?;
        await _setPlayingCollection(restoredCollectionId);
      } else if (catalog.collections.isNotEmpty) {
        await _setPlayingCollection(catalog.collections.first.id);
      }
    } else if (catalog.collections.isNotEmpty) {
      await _setPlayingCollection(catalog.collections.first.id);
    }
  }

  // --- Pure Lookup Helpers (Never touch AudioManager!) ---

  Collection? findCollectionById(String id) {
    if (id == BookCoverTheme.favoritesCollectionId) return null;
    for (final c in collectionsNotifier.value) {
      if (c.id == id) return c;
    }
    return null;
  }

  Collection? findCollectionForTrack(String trackId) {
    return _trackToCollection[trackId];
  }

  Track? findTrackById(String trackId) {
    for (final c in collectionsNotifier.value) {
      for (final t in c.tracks) {
        if (t.id == trackId) return t;
      }
    }
    return null;
  }

  BookCoverPalette paletteForTrack(Track? track) {
    if (track == null) return BookCoverTheme.favoritesPalette;
    final col = _trackToCollection[track.id];
    if (col != null) return BookCoverTheme.forCollection(col);
    return BookCoverTheme.favoritesPalette;
  }

  BookCoverPalette paletteForPlaying() {
    final track = playingTrackNotifier.value;
    if (track != null) return paletteForTrack(track);
    final col = playingCollectionNotifier.value;
    if (col != null) return BookCoverTheme.forCollection(col);
    if (playingCollectionId.value == BookCoverTheme.favoritesCollectionId) {
      return BookCoverTheme.favoritesPalette;
    }
    return BookCoverTheme.forCollectionId('philippians');
  }

  /// Resolves the tracks belonging to a collection ID (or virtual `'favorites'`).
  List<Track> tracksForCollectionId(String collectionId) {
    if (collectionId == BookCoverTheme.favoritesCollectionId) {
      return List<Track>.from(favoritesNotifier.value);
    }
    final col = findCollectionById(collectionId);
    return col?.tracks ?? const [];
  }

  // --- Playing Queue Management ---

  /// Internal queue setter. Only called on initial restore or when the user
  /// explicitly starts playback inside a different collection.
  Future<void> _setPlayingCollection(
    String collectionId, {
    bool stopExisting = false,
  }) async {
    if (stopExisting) {
      _audioManager.stop();
    }
    playingCollectionId.value = collectionId;

    if (collectionId == BookCoverTheme.favoritesCollectionId) {
      playingTracks.value = List<Track>.from(_favorites);
      playingCollectionNotifier.value = null;
    } else {
      final col =
          findCollectionById(collectionId) ??
          await _apiService.getCollection(collectionId);
      if (col != null) {
        playingTracks.value = col.tracks;
        playingCollectionNotifier.value = col;
      } else {
        playingTracks.value = [];
        playingCollectionNotifier.value = null;
      }
    }

    _lastStatuses = Map.from(_downloadManager.trackStatuses.value);
    await syncPlaylist();
  }

  void _onTrackStatusesChanged() {
    bool needsRebuild = false;
    final currentStatuses = _downloadManager.trackStatuses.value;

    for (final track in playingTracks.value) {
      final oldStatus = _lastStatuses[track.id];
      final newStatus = currentStatuses[track.id];

      if (oldStatus != newStatus) {
        if (newStatus == TrackStatus.downloaded ||
            oldStatus == TrackStatus.downloaded) {
          needsRebuild = true;
        }
      }
    }
    _lastStatuses = Map.from(currentStatuses);

    if (needsRebuild) {
      syncPlaylist();
    }
  }

  /// Locks and safely syncs the playing queue sequentially without overlapping calls.
  Future<void> syncPlaylist() async {
    while (_syncCompleter != null) {
      await _syncCompleter!.future;
    }

    _syncCompleter = Completer<void>();

    try {
      await _performSyncPlaylist();
    } finally {
      _syncCompleter!.complete();
      _syncCompleter = null;
    }
  }

  Future<void> _performSyncPlaylist() async {
    final currentTrack = _audioManager.currentSongNotifier.value;
    final currentPosition = _audioManager.progressNotifier.value.current;
    final wasPlaying =
        _audioManager.playButtonNotifier.value == ButtonState.playing;

    final List<Track> downloadedTracks = [];
    final List<String> filePaths = [];

    for (final track in playingTracks.value) {
      if (_downloadManager.trackStatuses.value[track.id] ==
          TrackStatus.downloaded) {
        final version = await _downloadManager.getActiveVersion(track);
        final file = await _storageService.getFileForVersion(version.id);

        if (file.existsSync()) {
          downloadedTracks.add(track);
          filePaths.add(file.path);
        }
      }
    }

    if (downloadedTracks.isNotEmpty) {
      final String? targetTrackId =
          currentTrack?.id ?? _initialTrackIdToRestore;
      final Duration? targetPosition = currentTrack != null
          ? currentPosition
          : _initialPositionToRestore;

      try {
        await _audioManager.setPlaylist(
          downloadedTracks,
          filePaths,
          initialTrackId: targetTrackId,
          initialPosition: targetPosition,
        );

        if (wasPlaying) {
          _audioManager.play();
        }
      } catch (e, st) {
        debugPrint('HomeManager: failed to sync playlist: $e\n$st');
      }
    }

    _initialTrackIdToRestore = null;
    _initialPositionToRestore = null;
  }

  Future<void> saveCurrentState() async {
    final currentTrack = _audioManager.currentSongNotifier.value;
    final currentPosition = _audioManager.progressNotifier.value.current;
    final currentCollection = playingCollectionId.value;

    if (currentTrack != null && currentCollection.isNotEmpty) {
      await _userSettings.savePlaybackState(
        currentCollection,
        currentTrack.id,
        currentPosition,
      );
    }
  }

  // --- Downloading ---

  Future<void> downloadCollection(Collection collection) async {
    activeAlbumDownloadId.value = collection.id;
    try {
      await _downloadManager.downloadCollection(collection);
    } finally {
      if (activeAlbumDownloadId.value == collection.id) {
        activeAlbumDownloadId.value = null;
      }
    }
  }

  Future<void> downloadFavorites() async {
    activeAlbumDownloadId.value = BookCoverTheme.favoritesCollectionId;
    try {
      for (final track in List<Track>.from(_favorites)) {
        if (_downloadManager.trackStatuses.value[track.id] ==
            TrackStatus.notDownloaded) {
          await _downloadManager.downloadTrack(track);
        }
      }
    } finally {
      if (activeAlbumDownloadId.value == BookCoverTheme.favoritesCollectionId) {
        activeAlbumDownloadId.value = null;
      }
    }
  }

  int downloadedCount(List<Track> tracks, Map<String, TrackStatus> statuses) {
    int count = 0;
    for (final track in tracks) {
      if (statuses[track.id] == TrackStatus.downloaded) count++;
    }
    return count;
  }

  // --- Playback ---

  /// Plays [track], switching the active playing queue to [collectionId] only
  /// when the user plays a track from a different collection. Browsing alone
  /// never interrupts playback.
  Future<void> playTrack(Track track, {String? collectionId}) async {
    final targetCollectionId =
        collectionId ?? _trackToCollection[track.id]?.id ?? playingCollectionId.value;

    final status = _downloadManager.trackStatuses.value[track.id];

    if (status == TrackStatus.notDownloaded) {
      _audioManager.pause();
      final success = await _downloadManager.downloadTrack(track);
      if (!success) return;
    }

    if (_downloadManager.trackStatuses.value[track.id] !=
        TrackStatus.downloaded) {
      return;
    }

    final needsQueueSwitch =
        targetCollectionId.isNotEmpty &&
        targetCollectionId != playingCollectionId.value;

    if (needsQueueSwitch) {
      await _setPlayingCollection(targetCollectionId, stopExisting: true);
    } else {
      // Ensure newly downloaded track (or updated favorites list) is in the queue.
      if (playingCollectionId.value == BookCoverTheme.favoritesCollectionId) {
        playingTracks.value = List<Track>.from(_favorites);
      }
      if (_audioManager.getIndexForTrackId(track.id) == -1) {
        await syncPlaylist();
      }
    }

    final index = _audioManager.getIndexForTrackId(track.id);
    if (index != -1) {
      await _audioManager.seekToStats(index);
      _audioManager.play();
      playingTrackNotifier.value = track;
      final owner = _trackToCollection[track.id];
      if (owner != null) {
        playingCollectionNotifier.value = owner;
      }
    }
  }

  /// Starts playback from the first downloaded track of [collectionId].
  Future<void> playCollection(String collectionId) async {
    final tracks = tracksForCollectionId(collectionId);
    if (tracks.isEmpty) return;

    final statuses = _downloadManager.trackStatuses.value;
    Track? firstDownloaded;
    for (final track in tracks) {
      if (statuses[track.id] == TrackStatus.downloaded) {
        firstDownloaded = track;
        break;
      }
    }

    await playTrack(
      firstDownloaded ?? tracks.first,
      collectionId: collectionId,
    );
  }

  Future<void> playNext() async {
    final currentItem = _audioManager.currentSongNotifier.value;
    final tracks = playingTracks.value;

    if (currentItem == null) {
      if (tracks.isNotEmpty) await playTrack(tracks.first);
      return;
    }

    final currentIndex = tracks.indexWhere((t) => t.id == currentItem.id);

    if (currentIndex != -1 && currentIndex < tracks.length - 1) {
      await playTrack(
        tracks[currentIndex + 1],
        collectionId: playingCollectionId.value,
      );
    } else if (currentIndex == tracks.length - 1 &&
        _audioManager.loopModeNotifier.value == LoopMode.off) {
      await _audioManager.seekToIndex(0);
      _audioManager.pause();
    }
  }

  Future<void> playPrevious() async {
    final currentItem = _audioManager.currentSongNotifier.value;
    if (currentItem == null) return;

    if (_audioManager.progressNotifier.value.current >
        const Duration(seconds: 3)) {
      _audioManager.seek(Duration.zero);
      return;
    }

    final tracks = playingTracks.value;
    final currentIndex = tracks.indexWhere((t) => t.id == currentItem.id);
    if (currentIndex > 0) {
      await playTrack(
        tracks[currentIndex - 1],
        collectionId: playingCollectionId.value,
      );
    } else {
      _audioManager.seek(Duration.zero);
    }
  }

  // --- Favorites ---
  Future<void> _initFavorites() async {
    _favorites.clear();
    final savedIds = await _userSettings.getFavoriteSongIds();
    if (savedIds.isNotEmpty) {
      for (final id in savedIds) {
        final track = findTrackById(id);
        if (track != null) {
          _favorites.add(track);
        }
      }
      favoritesNotifier.value = List<Track>.from(_favorites);
    }
  }

  void toggleFavorite(Track track) {
    final exists = _favorites.any((t) => t.id == track.id);
    if (exists) {
      _favorites.removeWhere((t) => t.id == track.id);
    } else {
      _favorites.add(track);
    }
    favoritesNotifier.value = List<Track>.from(_favorites);
    _userSettings.setFavoriteSongIds(_favorites.map((t) => t.id).toList());
  }

  bool isFavorite(Track track) => _favorites.any((t) => t.id == track.id);

  // --- Sharing ---

  Future<void> shareCurrentTrack() async {
    final currentItem = _audioManager.currentSongNotifier.value;
    if (currentItem == null) return;

    final trackToShare = findTrackById(currentItem.id);
    if (trackToShare != null) {
      await shareTrack(trackToShare);
    }
  }

  Future<void> shareTrack(Track track) async {
    final version = await _downloadManager.getActiveVersion(track);
    final file = await _storageService.getFileForVersion(version.id);

    if (file.existsSync()) {
      final params = ShareParams(
        text: '${track.title} (${track.reference})',
        files: [XFile(file.path, mimeType: 'audio/mpeg')],
      );
      await SharePlus.instance.share(params);
    } else {
      final params = ShareParams(
        uri: Uri.tryParse(version.url),
        text: '${track.title} (${track.reference})',
      );
      await SharePlus.instance.share(params);
    }
  }

  void dispose() {
    _audioManager.progressNotifier.removeListener(_onProgressChanged);
    _audioManager.currentSongNotifier.removeListener(_onCurrentSongChanged);
    _downloadManager.trackStatuses.removeListener(_onTrackStatusesChanged);
    _audioManager.playButtonNotifier.removeListener(_onPlayButtonChanged);
  }
}
