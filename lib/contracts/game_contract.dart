// SHARED CONTRACT between the game (lib/game), the app (lib/ui, lib/data)
// and the content files (lib/content).
//
// Everyone codes against this file, so nobody has to wait for anyone else.
// Do NOT change it on your own branch. If something is missing, agree on
// the change in the team chat first, then one person changes it on main.
import 'package:flutter/foundation.dart';

/// Tile behaviour codes used in level files (SRS section 4.3).
enum TileCode {
  safe('S'),
  betrayal('B'),
  halfGone('H'),
  fakeConfidence('C'),
  spinCycle('R'),
  invisible('I'),
  gravity('G'),
  delayedTroll('D'),
  fakeFinish('F'),
  gap('X'),
  barrier('J'),
  lowBar('L');

  const TileCode(this.code);

  /// The single letter used in level JSON files.
  final String code;

  static TileCode fromCode(String code) => values.firstWhere(
        (t) => t.code == code,
        orElse: () => throw FormatException('Unknown tile code "$code"'),
      );
}

/// Why an attempt ended (SRS section 4.6). Drives the death message.
enum DeathCause {
  fell,
  barrier,
  lowBar,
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
    this.ghostsEnabled = true,
    this.hapticsEnabled = true,
    this.screenShakeEnabled = true,
    this.buttonControls = false,
    this.swipeThresholdDp = 24,
  });

  final bool ghostsEnabled;
  final bool hapticsEnabled;
  final bool screenShakeEnabled;

  /// Show on-screen ◀ ▲ ▼ ▶ buttons instead of swipes (FR-06).
  final bool buttonControls;
  final double swipeThresholdDp;
}

/// A finished level, handed to the app for saving and the leaderboard.
@immutable
class RunResult {
  const RunResult({
    required this.levelId,
    required this.timeMs,
    required this.deaths,
    required this.checkpointsUsed,
    this.noCheckpoint = false,
  });

  final String levelId;
  final int timeMs;
  final int deaths;
  final int checkpointsUsed;
  final bool noCheckpoint;
}

/// The player triggered a pattern slot for the first time (FR-43).
@immutable
class PatternDiscovery {
  const PatternDiscovery({
    required this.levelId,
    required this.patternId,
    required this.slotIndex,
    required this.tile,
  });

  final String levelId;

  /// Key from the level file's "patterns" map, e.g. "P1".
  final String patternId;
  final int slotIndex;
  final TileCode tile;
}

/// Events the game reports to the app. All optional.
@immutable
class GameCallbacks {
  const GameCallbacks({
    this.onDeath,
    this.onCheckpoint,
    this.onPatternDiscovered,
    this.onLevelComplete,
  });

  final void Function(DeathCause cause, int deathsThisRun)? onDeath;
  final void Function(int checkpointIndex)? onCheckpoint;
  final void Function(PatternDiscovery discovery)? onPatternDiscovered;
  final void Function(RunResult result)? onLevelComplete;
}

/// Flame overlay names. The game shows and hides them with
/// `overlays.add(...)` / `overlays.remove(...)`; the app supplies the
/// widgets in `GameWidget.overlayBuilderMap`.
abstract final class GameOverlays {
  /// Always on while playing: deaths, timer, progress bar, pause button.
  static const hud = 'hud';
  static const pause = 'pause';

  /// Shown on death. Read `lastDeathCause` for the message.
  static const death = 'death';

  /// Shown when the real finish is crossed. Read `result`.
  static const levelComplete = 'levelComplete';

  /// On-screen buttons, shown when `GameSettings.buttonControls` is true.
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

  /// 0.0 at the start, 1.0 at the real finish.
  ValueListenable<double> get progress;

  /// Checkpoint positions on the same 0.0–1.0 scale, for the HUD bar.
  List<double> get checkpointMarks;
  ValueListenable<DeathCause?> get lastDeathCause;

  /// Set once the level is finished, otherwise null.
  RunResult? get result;

  void pauseGame();
  void resumeGame();
  void restartLevel();
  void retryFromCheckpoint();

  // Inputs for the on-screen buttons (FR-06).
  void moveLeft();
  void moveRight();
  void jump();
  void slide();
}
