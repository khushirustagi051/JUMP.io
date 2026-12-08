// SHARED CONTRACT: sound names. See game_contract.dart for the rules.
//
// Sound files go in assets/audio/ with exactly these names. A missing file is
// silently skipped, so code can call these before the sounds exist.
import 'package:flame_audio/flame_audio.dart';

enum Sfx {
  jump,
  land,
  laneChange,
  trap,
  death,
  checkpoint,
  fakeFinish,
  levelComplete,
  uiTap;

  /// e.g. assets/audio/sfx/laneChange.wav
  String get file => 'sfx/$name.wav';
}

enum Music {
  menu,
  level;

  /// e.g. assets/audio/music/menu.ogg
  String get file => 'music/$name.ogg';
}

abstract final class GameAudio {
  /// 0.0–1.0, set by the app from Settings.
  static double sfxVolume = 1.0;
  static double musicVolume = 0.6;

  static Future<void> play(Sfx sfx) async {
    if (sfxVolume <= 0) return;
    try {
      await FlameAudio.play(sfx.file, volume: sfxVolume);
    } catch (_) {
      // File not added yet: stay silent.
    }
  }

  static Future<void> playMusic(Music music) async {
    if (musicVolume <= 0) return;
    try {
      await FlameAudio.bgm.play(music.file, volume: musicVolume);
    } catch (_) {
      // File not added yet: stay silent.
    }
  }

  static Future<void> stopMusic() async {
    try {
      await FlameAudio.bgm.stop();
    } catch (_) {}
  }
}
