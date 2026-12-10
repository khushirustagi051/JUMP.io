// SHARED CONTRACT: sound names. See game_contract.dart for the rules.
//
// Sound files go in assets/audio/ with exactly these names. A missing file is
// silently skipped, so code can call these before the sounds exist.
import 'dart:math' as math;

import 'package:flame_audio/flame_audio.dart';

enum Sfx {
  charge,
  jump,
  land,
  heavyLand,
  bump,
  crumble,
  rumble,
  slide,
  spikes,
  trap,
  splat,
  checkpoint,
  fakeFinish,
  levelComplete,
  uiTap;

  /// e.g. assets/audio/sfx/levelComplete.wav
  String get file => 'sfx/$name.wav';

  /// Every take of this sound (one is picked at random, so repeats vary).
  List<String> get files => this == Sfx.jump ? const ['sfx/jump.wav', 'sfx/jump_2.wav', 'sfx/jump_3.wav'] : [file];
}

enum Music {
  menu,

  /// Sunset Meadow.
  level,

  /// Fallen Kingdom: darker.
  ruins,

  /// Hollow Depths: darkest.
  depths;

  /// e.g. assets/audio/music/menu.ogg
  String get file => 'music/$name.ogg';
}

abstract final class GameAudio {
  /// 0.0–1.0, set by the app from Settings.
  static double sfxVolume = 1.0;
  static double musicVolume = 0.4;

  static Music? _current;

  /// Preloaded players per sound. Creating a player per sound stutters on
  /// Android, so they are made once at start-up.
  static final Map<String, AudioPool> _pools = {};
  static final _pick = math.Random();

  static Future<void> preload() async {
    try {
      // Pauses the music when the app goes to the background, resumes it
      // when you come back.
      await FlameAudio.bgm.initialize();
    } catch (_) {}
    for (final s in Sfx.values) {
      for (final f in s.files) {
        try {
          _pools[f] = await FlameAudio.createPool(f, maxPlayers: s == Sfx.land || s == Sfx.uiTap ? 3 : 2);
        } catch (_) {
          // File not added yet: stay silent.
        }
      }
    }
  }

  static Future<void> play(Sfx sfx) async {
    if (sfxVolume <= 0) return;
    try {
      final files = sfx.files;
      final file = files[_pick.nextInt(files.length)];
      final pool = _pools[file];
      if (pool != null) {
        await pool.start(volume: sfxVolume);
      } else {
        await FlameAudio.play(file, volume: sfxVolume);
      }
    } catch (_) {
      // File not added yet: stay silent.
    }
  }

  static Future<void> playMusic(Music music) async {
    if (musicVolume <= 0 || _current == music) return;
    _current = music;
    try {
      await FlameAudio.bgm.play(music.file, volume: musicVolume);
    } catch (_) {
      try {
        // Fall back to the generated .wav loop.
        await FlameAudio.bgm.play(music.file.replaceAll('.ogg', '.wav'), volume: musicVolume);
      } catch (_) {
        // No music yet: stay silent.
      }
    }
  }

  static Future<void> stopMusic() async {
    _current = null;
    try {
      await FlameAudio.bgm.stop();
    } catch (_) {}
  }
}
