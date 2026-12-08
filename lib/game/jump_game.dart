// PLACEHOLDER, OWNED BY PERSON A, who replaces this whole file on feat/game.
//
// It already has the real constructor and implements JumpGameApi, so the app
// (Person B) can build screens and overlays against it before the real game
// exists. Keep the constructor and JumpGameApi when replacing it.
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';

import '../contracts/game_contract.dart';

class JumpGame extends FlameGame implements JumpGameApi {
  JumpGame({
    required this.levelId,
    required this.settings,
    required this.callbacks,
  });

  @override
  final String levelId;
  final GameSettings settings;
  final GameCallbacks callbacks;

  final _deaths = ValueNotifier<int>(0);
  final _elapsedMs = ValueNotifier<int>(0);
  final _progress = ValueNotifier<double>(0);
  final _lastDeathCause = ValueNotifier<DeathCause?>(null);
  double _elapsedExact = 0;

  @override
  ValueListenable<int> get deaths => _deaths;
  @override
  ValueListenable<int> get elapsedMs => _elapsedMs;
  @override
  ValueListenable<double> get progress => _progress;
  @override
  List<double> get checkpointMarks => const [0.33, 0.66];
  @override
  ValueListenable<DeathCause?> get lastDeathCause => _lastDeathCause;
  @override
  RunResult? get result => null;

  @override
  void update(double dt) {
    super.update(dt);
    _elapsedExact += dt * 1000;
    _elapsedMs.value = _elapsedExact.round();
  }

  @override
  void pauseGame() => pauseEngine();
  @override
  void resumeGame() => resumeEngine();
  @override
  void restartLevel() {
    _elapsedExact = 0;
    _deaths.value = 0;
  }

  @override
  void retryFromCheckpoint() {}
  @override
  void moveLeft() {}
  @override
  void moveRight() {}
  @override
  void jump() {}

  /// Placeholder: counts a fake death so overlays can be tested.
  @override
  void slide() {
    _deaths.value++;
    _lastDeathCause.value = DeathCause.fell;
    callbacks.onDeath?.call(DeathCause.fell, _deaths.value);
  }
}
