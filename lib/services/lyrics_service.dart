import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:scripturesongs/models/lyrics_models.dart';

class LyricsService {
  final AssetBundle _bundle;
  final Map<String, SyncedLyrics?> _cache = {};

  LyricsService({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  /// Loads synced lyrics for [versionId] from `assets/lyrics/<versionId>.json`.
  ///
  /// Returns `null` if no lyrics file exists yet or cannot be parsed, caching
  /// the result so subsequent lookups do not throw or re-read from the bundle.
  Future<SyncedLyrics?> getLyricsForVersion(String versionId) async {
    if (_cache.containsKey(versionId)) {
      return _cache[versionId];
    }

    try {
      final raw = await _bundle.loadString('assets/lyrics/$versionId.json');
      final decoded = json.decode(raw);
      if (decoded is! Map<String, dynamic>) {
        _cache[versionId] = null;
        return null;
      }
      final lyrics = SyncedLyrics.fromJson(decoded);
      _cache[versionId] = lyrics.lines.isEmpty ? null : lyrics;
      return _cache[versionId];
    } on FlutterError {
      _cache[versionId] = null;
      return null;
    } catch (e) {
      debugPrint('LyricsService: failed to load $versionId: $e');
      _cache[versionId] = null;
      return null;
    }
  }

  /// Convenience helper indicating whether non-empty synced lyrics exist for [versionId].
  Future<bool> hasLyricsForVersion(String versionId) async {
    return (await getLyricsForVersion(versionId)) != null;
  }

  /// Returns cached lyrics synchronously if already loaded, otherwise `null`.
  SyncedLyrics? getCachedLyrics(String versionId) => _cache[versionId];

  void clearCache() => _cache.clear();
}
