import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:swirl_hour/audio/haptics.dart';
import 'package:swirl_hour/audio/sfx.dart';

void main() {
  test('every Sfx, pipe loop and music track has its wav in assets/sfx', () {
    final paths = [
      for (final s in Sfx.values) sfxAsset(s),
      for (final l in PipeLoop.values) pipeAsset(l),
      for (final t in MusicTrack.values) musicAsset(t),
    ];
    for (final p in paths) {
      expect(File('assets/$p').existsSync(), isTrue, reason: p);
    }
    expect(sfxAsset(Sfx.sugarRush), 'sfx/sugar_rush.wav');
    expect(sfxAsset(Sfx.countdownGo), 'sfx/countdown_go.wav');
    expect(sfxAsset(Sfx.uiTap), 'sfx/ui_tap.wav');
  });

  test('disabled audio and haptics never throw', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    Audio.disabled = true;
    final a = Audio.instance;
    for (final s in Sfx.values) {
      a.play(s);
    }
    a
      ..setPipeLoop(PipeLoop.left)
      ..setPipeLoop(PipeLoop.right)
      ..setPipeLoop(null)
      ..music(MusicTrack.shop)
      ..pauseAll()
      ..resumeAll()
      ..soundOn = false
      ..musicOn = false
      ..soundOn = true
      ..musicOn = true;
    Haptics.enabled = false;
    Haptics.tap();
    Haptics.enabled = true;
    Haptics.tap();
    Haptics.neat();
    Haptics.slip();
    Haptics.heavy();
  });
}
