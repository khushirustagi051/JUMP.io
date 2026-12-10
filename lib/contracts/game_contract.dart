// SHARED CONTRACT between the game (lib/game), the app (lib/ui, lib/data)
// and the content files (lib/content).
//
// v2: 2D side-view climber. The level is a stack of screen-sized rooms, the
// player walks left and right and holds JUMP to charge a jump.
import 'package:flutter/foundation.dart';

/// Platform types. [code] is the character used in level grids
/// (docs/LEVEL_FORMAT.md).
enum TileCode {
  safe('='),
  wall('#'),
  betrayal('B'),
  halfGone('H'),
  fakeConfidence('C'),
  spinCycle('R'),
  invisible('I'),
  delayedTroll('D'),
  spikes('^'),

  /// Not a platform: a column of cells where gravity is lower.
  gravity('G'),

  /// Not a platform: a finish flag that lies.
  fakeFinish('F'),

  /// A pattern platform: digits 1-9 in a grid, scripted per level.
  pattern('1');

  const TileCode(this.code);

  /// The single character used in level grids.
  final String code;

  static TileCode? fromCode(String code) {
    if ('123456789'.contains(code) && code.length == 1) return pattern;
    for (final t in values) {
      if (t.code == code) return t;
    }
    return null;
  }

  /// True for the trolls (everything except plain platforms and walls).
  bool get isTrap => this != safe && this != wall;
}

/// Why an attempt ended. Drives the death message.
enum DeathCause {
  fell,
  spikes,
  betrayal,
  halfGone,
  fakeConfidence,
  spinCycle,
  invisible,
  gravity,
  delayedTroll,
  fakeFinish,
}

/// Player settings the game needs. The app owns and saves them.
@immutable
class GameSettings {
  const GameSettings({
    this.hapticsEnabled = true,
    this.screenShakeEnabled = true,
  });

  final bool hapticsEnabled;
  final bool screenShakeEnabled;
}

/// A finished level, handed to the app for saving.
@immutable
class RunResult {
  const RunResult({
    required this.levelId,
    required this.timeMs,
    required this.deaths,
    required this.checkpointsUsed,
  });

  final String levelId;
  final int timeMs;
  final int deaths;
  final int checkpointsUsed;
}

/// Events the game reports to the app. All optional.
@immutable
class GameCallbacks {
  const GameCallbacks({
    this.onDeath,
    this.onCheckpoint,
    this.onTrapDiscovered,
    this.onLevelComplete,
  });

  final void Function(DeathCause cause, int deathsThisRun)? onDeath;
  final void Function(int checkpointIndex)? onCheckpoint;

  /// The player set off this kind of trap for the first time this run.
  final void Function(TileCode trap)? onTrapDiscovered;
  final void Function(RunResult result)? onLevelComplete;
}

/// Flame overlay names. The game shows and hides them with
/// `overlays.add(...)` / `overlays.remove(...)`; the app supplies the
/// widgets in `GameWidget.overlayBuilderMap`.
abstract final class GameOverlays {
  /// Always on while playing: deaths, height, pause button.
  static const hud = 'hud';
  static const pause = 'pause';

  /// Shown on death. Read `lastDeathCause` for the message.
  static const death = 'death';

  /// Shown when the real finish is reached. Read `result`.
  static const levelComplete = 'levelComplete';

  /// On-screen < > JUMP buttons.
  static const controls = 'controls';
}

/// What the app may read from and do to a running game.
///
/// Implemented by `JumpGame` in lib/game/jump_game.dart, whose constructor is:
/// `JumpGame({required String levelId, required GameSettings settings,
///   required GameCallbacks callbacks})`.
/// The level is loaded from `assets/levels/<levelId>.json`.
abstract interface class JumpGameApi {
  String get levelId;
  ValueListenable<int> get deaths;
  ValueListenable<int> get elapsedMs;

  /// Height climbed, in metres (1 grid cell = 1 m).
  ValueListenable<int> get heightM;

  /// 0.0 at the start, 1.0 at the real finish.
  ValueListenable<double> get progress;

  /// Checkpoint positions on the same 0.0–1.0 scale, for a HUD bar.
  List<double> get checkpointMarks;

  /// Name of the biome the player is in, e.g. "SUNSET MEADOW".
  ValueListenable<String> get zoneName;

  ValueListenable<DeathCause?> get lastDeathCause;

  /// How far the last fatal fall was, in screens (0 when it wasn't a fall).
  double get lastFallScreens;

  /// True while the jump button is held and the jump is charging.
  ValueListenable<bool> get charging;

  /// Set once the level is finished, otherwise null.
  RunResult? get result;

  void pauseGame();
  void resumeGame();
  void restartLevel();
  void retryFromCheckpoint();

  // Inputs for the on-screen buttons.
  void setLeft(bool down);
  void setRight(bool down);
  void jumpPress();
  void jumpRelease();
}
