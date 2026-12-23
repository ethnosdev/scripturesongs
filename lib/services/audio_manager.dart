import 'dart:async';

import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:material_ui/material_ui.dart';
import 'package:scripturesongs/models/catalog_models.dart';

class AudioManager {
  final _audioPlayer = AudioPlayer();

  final currentSongNotifier = ValueNotifier<MediaItem?>(null);
  final isFirstSongNotifier = ValueNotifier<bool>(true);
  final isLastSongNotifier = ValueNotifier<bool>(true);
  final playButtonNotifier = ValueNotifier<ButtonState>(ButtonState.paused);
  final loopModeNotifier = ValueNotifier<LoopMode>(LoopMode.off);

  final progressNotifier = ValueNotifier<ProgressBarState>(
    ProgressBarState(
      current: Duration.zero,
      buffered: Duration.zero,
      total: Duration.zero,
    ),
  );

  static const _fadeInDuration = Duration(milliseconds: 220);
  static const _fadeOutDuration = Duration(milliseconds: 240);
  static const _fadeStepDuration = Duration(milliseconds: 16);

  final List<StreamSubscription<dynamic>> _subscriptions = [];
  int _fadeToken = 0;
  double _currentVolume = 1.0;
  bool _isFadingOut = false;

  AudioManager() {
    _init();
  }

  void _init() {
    _listenForPlayerState();
    _listenForPosition();
    _listenForBufferedPosition();
    _listenForDuration();
    _listenForSequenceState();
    _listenForLoopMode();
  }

  Future<void> setPlaylist(
    List<Track> tracks,
    List<String> filePaths, {
    String? initialTrackId,
    Duration? initialPosition,
  }) async {
    if (tracks.isEmpty || tracks.length != filePaths.length) return;

    final List<AudioSource> audioSources = List.generate(tracks.length, (
      index,
    ) {
      final track = tracks[index];
      return AudioSource.file(
        filePaths[index],
        tag: MediaItem(
          id: track.id,
          title: track.title,
          artist: track.reference,
        ),
      );
    });

    int initialIndex = 0;
    if (initialTrackId != null) {
      final index = tracks.indexWhere((t) => t.id == initialTrackId);
      if (index != -1) {
        initialIndex = index;
      } else {
        initialPosition = Duration.zero;
      }
    }

    await _audioPlayer.setAudioSources(
      audioSources,
      initialIndex: initialIndex,
      initialPosition: initialPosition ?? Duration.zero,
    );
  }

  int getIndexForTrackId(String trackId) {
    final sequence = _audioPlayer.sequence;
    for (int i = 0; i < sequence.length; i++) {
      final tag = sequence[i].tag;
      if (tag is MediaItem && tag.id == trackId) {
        return i;
      }
    }
    return -1;
  }

  void _listenForSequenceState() {
    _subscriptions.add(
      _audioPlayer.sequenceStateStream.listen((sequenceState) {
        final currentItem = sequenceState.currentSource;
        if (currentItem?.tag is MediaItem) {
          currentSongNotifier.value = currentItem!.tag as MediaItem;
        }

        final currentIndex = sequenceState.currentIndex;
        isFirstSongNotifier.value = currentIndex == 0;
        isLastSongNotifier.value =
            currentIndex == sequenceState.sequence.length - 1;
      }),
    );
  }

  void _listenForPlayerState() {
    _subscriptions.add(
      _audioPlayer.playerStateStream.listen((playerState) {
        final isPlaying = playerState.playing;
        final processingState = playerState.processingState;

        if (processingState == ProcessingState.completed) {
          if (_audioPlayer.loopMode == LoopMode.off &&
              _audioPlayer.currentIndex == _audioPlayer.sequence.length - 1) {
            _audioPlayer.seek(Duration.zero, index: 0);
            _audioPlayer.pause();
          }
        }

        if (processingState == ProcessingState.loading ||
            processingState == ProcessingState.buffering) {
          playButtonNotifier.value = ButtonState.loading;
        } else if (!isPlaying || _isFadingOut) {
          playButtonNotifier.value = ButtonState.paused;
        } else {
          playButtonNotifier.value = ButtonState.playing;
        }
      }),
    );
  }

  // --- Controls ---

  void play() {
    final token = ++_fadeToken;
    _isFadingOut = false;
    final startVolume = _audioPlayer.playing ? _currentVolume : 0.0;
    if (_audioPlayer.playing) {
      playButtonNotifier.value = ButtonState.playing;
    }
    unawaited(_playWithFade(token, startVolume));
  }

  Future<void> _playWithFade(int token, double startVolume) async {
    await _setVolumeSafe(startVolume);
    if (token != _fadeToken) return;
    unawaited(_audioPlayer.play());
    await _fadeVolume(to: 1.0, duration: _fadeInDuration, token: token);
  }

  void pause() {
    if (!_audioPlayer.playing && !_isFadingOut) return;
    if (_isFadingOut) return;

    final token = ++_fadeToken;
    _isFadingOut = true;
    // Reflect paused state immediately so the button feels responsive while fading out.
    playButtonNotifier.value = ButtonState.paused;
    unawaited(_fadeOutAndPause(token));
  }

  Future<void> _fadeOutAndPause(int token) async {
    await _fadeVolume(to: 0.0, duration: _fadeOutDuration, token: token);
    if (token != _fadeToken) return;
    await _audioPlayer.pause();
    _isFadingOut = false;
    // Restore volume to full so lock-screen / headset resumes are never silent.
    await _setVolumeSafe(1.0);
  }

  Future<void> _fadeVolume({
    required double to,
    required Duration duration,
    required int token,
  }) async {
    final from = _currentVolume;
    final delta = to - from;
    if (delta.abs() < 0.005 || duration <= Duration.zero) {
      await _setVolumeSafe(to);
      return;
    }

    final totalMs = duration.inMilliseconds;
    final stopwatch = Stopwatch()..start();

    while (token == _fadeToken) {
      final elapsedMs = stopwatch.elapsedMilliseconds;
      final t = (elapsedMs / totalMs).clamp(0.0, 1.0);
      // Perceptual curve: quadratic ease-in for fade-in, ease-out-into-silence for fade-out.
      final curved = to > from ? t * t : 1.0 - (1.0 - t) * (1.0 - t);
      await _setVolumeSafe(from + delta * curved);
      if (t >= 1.0) break;
      await Future<void>.delayed(_fadeStepDuration);
    }
  }

  Future<void> _setVolumeSafe(double volume) async {
    final clamped = volume.clamp(0.0, 1.0);
    _currentVolume = clamped;
    try {
      await _audioPlayer.setVolume(clamped);
    } catch (_) {
      // Ignore if player was disposed mid-fade.
    }
  }

  void _cancelFade() {
    _fadeToken++;
    _isFadingOut = false;
  }

  void seek(Duration position) => _audioPlayer.seek(position);
  void previous() => _audioPlayer.seekToPrevious();

  Future<void> seekToIndex(int index) async {
    await _audioPlayer.seek(Duration.zero, index: index);
  }

  Future<bool> next() async {
    if (_audioPlayer.hasNext) {
      await _audioPlayer.seekToNext();
      return true;
    }
    return false;
  }

  Future<void> seekToStats(int index) async =>
      await _audioPlayer.seek(Duration.zero, index: index);

  void stop() async {
    _cancelFade();
    await _audioPlayer.stop();
    await _setVolumeSafe(1.0);
    currentSongNotifier.value = null;
  }

  void cycleLoopMode() {
    final current = _audioPlayer.loopMode;
    final next = switch (current) {
      LoopMode.off => LoopMode.all,
      LoopMode.all => LoopMode.one,
      LoopMode.one => LoopMode.off,
    };
    _audioPlayer.setLoopMode(next);
  }

  void _listenForLoopMode() {
    _subscriptions.add(
      _audioPlayer.loopModeStream.listen((mode) {
        loopModeNotifier.value = mode;
      }),
    );
  }

  void _listenForPosition() {
    // High-resolution (~100–150ms) position stream for crisp lyric phrase cues.
    final stream = _audioPlayer.createPositionStream(
      minPeriod: const Duration(milliseconds: 100),
      maxPeriod: const Duration(milliseconds: 150),
    );
    _subscriptions.add(
      stream.listen((position) {
        final old = progressNotifier.value;
        if (old.current == position) return;
        progressNotifier.value = ProgressBarState(
          current: position,
          buffered: old.buffered,
          total: old.total,
        );
      }),
    );
  }

  void _listenForBufferedPosition() {
    _subscriptions.add(
      _audioPlayer.bufferedPositionStream.listen((buffered) {
        final old = progressNotifier.value;
        if (old.buffered == buffered) return;
        progressNotifier.value = ProgressBarState(
          current: old.current,
          buffered: buffered,
          total: old.total,
        );
      }),
    );
  }

  void _listenForDuration() {
    _subscriptions.add(
      _audioPlayer.durationStream.listen((total) {
        final nextTotal = total ?? Duration.zero;
        final old = progressNotifier.value;
        if (old.total == nextTotal) return;
        progressNotifier.value = ProgressBarState(
          current: old.current,
          buffered: old.buffered,
          total: nextTotal,
        );
      }),
    );
  }

  void dispose() {
    _cancelFade();
    for (final sub in _subscriptions) {
      sub.cancel();
    }
    _audioPlayer.dispose();
  }
}

enum ButtonState { paused, playing, loading }

class ProgressBarState {
  final Duration current;
  final Duration buffered;
  final Duration total;
  ProgressBarState({
    required this.current,
    required this.buffered,
    required this.total,
  });
}
