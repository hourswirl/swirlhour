import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Sound API. Every value maps to `assets/sfx/<snake_case>.wav`.
enum Sfx {
  neat,
  fine,
  blob,
  smudge,
  bell,
  sugarRush,
  cherry,
  swirl,
  tips,
  orderUp,
  slump,
  tick,
  timeAdd,
  closing,
  uiTap,
  unlock,
  buy,
  countdownTick,
  countdownGo,
  ribbon,
  newBest,
}

enum PipeLoop { left, right, cream }

enum MusicTrack { shop, rush }

/// `sugarRush` -> `sugar_rush`.
String _snake(String camel) => camel.replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]!.toLowerCase()}');

/// Asset path (relative to `assets/`, the audio cache prefix) for a sound.
String sfxAsset(Sfx s) => 'sfx/${_snake(s.name)}.wav';
String pipeAsset(PipeLoop l) => 'sfx/pipe_${l.name}.wav';
String musicAsset(MusicTrack t) => 'sfx/music_${t.name}.wav';

/// Real playback with audioplayers.
///
/// - One-shots go round a small pool of low-latency players, so rapid Neats
///   overlap instead of cutting each other off, and no player is ever leaked.
/// - The three pipe beds each have their own looping player, prepared once;
///   a switch starts the new bed before pausing the old one (no gap).
/// - Music has one looping player.
/// - [pauseAll] / [resumeAll] (Whisk Break) hold the loops; one-shots still
///   play so the break's own buttons tick.
/// - The app going to the background pauses everything; coming back
///   resumes what should be playing.
/// - No call ever throws: every platform error is caught and dropped.
class Audio {
  Audio._();
  static final Audio instance = Audio._();

  /// Tests set this to true: every call becomes a no-op.
  static bool disabled = false;

  static const int _poolSize = 8;
  static const double _musicVolume = 0.45;
  static const double _pipeVolume = 0.7;

  bool _ready = false;
  final List<AudioPlayer> _pool = [];
  final List<Sfx?> _poolSrc = [];
  int _next = 0;
  final Map<PipeLoop, AudioPlayer> _pipes = {};
  AudioPlayer? _musicPlayer;

  PipeLoop? _loop; // wanted pipe bed
  PipeLoop? _loopPlaying; // bed actually sounding
  MusicTrack? _track; // wanted music
  MusicTrack? _trackLoaded; // source on the music player
  bool _musicPlaying = false;
  bool _musicRetry = false; // web: blocked until the first user gesture
  bool _held = false; // pauseAll (Whisk Break)
  bool _background = false; // app hidden
  AppLifecycleListener? _lifecycle;

  bool _soundOn = true;
  bool _musicOn = true;

  /// Sound effects and pipe beds. Applies at once.
  bool get soundOn => _soundOn;
  set soundOn(bool v) {
    if (_soundOn == v) return;
    _soundOn = v;
    if (!v) _stopPool();
    _syncPipe();
  }

  /// Music loops. Applies at once.
  bool get musicOn => _musicOn;
  set musicOn(bool v) {
    if (_musicOn == v) return;
    _musicOn = v;
    _syncMusic();
  }

  bool get _live => !disabled && _ready;

  Future<void> init() async {
    if (disabled || _ready) return;
    try {
      await AudioPlayer.global.setAudioContext(
        AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build(),
      );
    } catch (e) {
      _log('context', e);
    }
    for (var i = 0; i < _poolSize; i++) {
      final p = AudioPlayer();
      _pool.add(p);
      _poolSrc.add(null);
      await _safe(() => p.setPlayerMode(PlayerMode.lowLatency));
      await _safe(() => p.setReleaseMode(ReleaseMode.stop));
    }
    for (final l in PipeLoop.values) {
      final p = AudioPlayer();
      _pipes[l] = p;
      await _safe(() => p.setReleaseMode(ReleaseMode.loop));
      await _safe(() => p.setVolume(_pipeVolume));
      unawaited(_safe(() => p.setSource(AssetSource(pipeAsset(l)))));
    }
    final m = AudioPlayer();
    _musicPlayer = m;
    await _safe(() => m.setReleaseMode(ReleaseMode.loop));
    await _safe(() => m.setVolume(_musicVolume));
    // Warm the cache so the first Neat isn't late.
    unawaited(_safe(() => AudioCache.instance.loadAll([for (final s in Sfx.values) sfxAsset(s)])));
    try {
      _lifecycle = AppLifecycleListener(onHide: _onHide, onShow: _onShow);
    } catch (e) {
      _log('lifecycle', e);
    }
    _ready = true;
    _syncMusic();
  }

  void play(Sfx s) {
    if (!_live || !_soundOn || _background) return;
    if (_musicRetry) _syncMusic();
    final i = _next;
    _next = (_next + 1) % _poolSize;
    final p = _pool[i];
    final same = _poolSrc[i] == s;
    _poolSrc[i] = s;
    unawaited(
      _safe(() async {
        await p.stop();
        if (same) {
          await p.resume();
        } else {
          await p.play(AssetSource(sfxAsset(s)));
        }
      }),
    );
  }

  /// The squish bed while bags are held; null stops it.
  void setPipeLoop(PipeLoop? loop) {
    if (disabled) return;
    _loop = loop;
    _syncPipe();
  }

  /// The music loop; null is silence. Starting a track also ends a
  /// [pauseAll] hold, since a new screen is in charge.
  void music(MusicTrack? track) {
    if (disabled) return;
    if (track != null) _held = false;
    _track = track;
    _syncMusic();
    _syncPipe();
  }

  void pauseAll() {
    if (disabled) return;
    _held = true;
    _syncPipe();
    _syncMusic();
  }

  void resumeAll() {
    if (disabled) return;
    _held = false;
    _syncPipe();
    _syncMusic();
  }

  void _onHide() {
    _background = true;
    _stopPool();
    _syncPipe();
    _syncMusic();
  }

  void _onShow() {
    _background = false;
    _syncPipe();
    _syncMusic();
  }

  void _stopPool() {
    if (!_live) return;
    for (final p in _pool) {
      unawaited(_safe(p.stop));
    }
  }

  void _syncPipe() {
    if (!_live) return;
    final want = (_soundOn && !_held && !_background) ? _loop : null;
    if (want == _loopPlaying) return;
    final old = _loopPlaying;
    _loopPlaying = want;
    // Start the new bed first, then silence the old one: no gap.
    if (want != null) {
      final p = _pipes[want]!;
      unawaited(
        _safe(() async {
          if (p.source == null) await p.setSource(AssetSource(pipeAsset(want)));
          await p.resume();
        }),
      );
    }
    if (old != null) {
      final p = _pipes[old]!;
      unawaited(
        _safe(() async {
          await p.pause();
          await p.seek(Duration.zero);
        }),
      );
    }
  }

  void _syncMusic() {
    if (!_live) return;
    final m = _musicPlayer!;
    final want = (_musicOn && !_held && !_background) ? _track : null;
    _musicRetry = false;
    if (want == null) {
      if (_musicPlaying) {
        _musicPlaying = false;
        unawaited(_safe(m.pause));
      }
      return;
    }
    if (_musicPlaying && _trackLoaded == want) return;
    final switching = _trackLoaded != want;
    _trackLoaded = want;
    _musicPlaying = true;
    unawaited(() async {
      try {
        if (switching) {
          await m.stop();
          await m.setSource(AssetSource(musicAsset(want)));
        }
        await m.resume();
      } catch (e) {
        // Web blocks audio until the first tap: try again on the next sound.
        _musicPlaying = false;
        if (switching) _trackLoaded = null;
        _musicRetry = true;
        _log('music', e);
      }
    }());
  }

  static Future<void> _safe(Future<void> Function() f) async {
    try {
      await f();
    } catch (e) {
      _log('player', e);
    }
  }

  static void _log(String where, Object e) {
    if (kDebugMode) debugPrint('Audio ($where): $e');
  }

  /// Releases every player (not used by the app, which keeps them for life).
  Future<void> dispose() async {
    _lifecycle?.dispose();
    for (final p in [..._pool, ..._pipes.values, ?_musicPlayer]) {
      await _safe(p.dispose);
    }
    _pool.clear();
    _poolSrc.clear();
    _pipes.clear();
    _musicPlayer = null;
    _ready = false;
  }
}
