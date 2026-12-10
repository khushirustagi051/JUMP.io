import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import '../../contracts/game_contract.dart';
import '../../contracts/levels.dart';
import '../../data/progress.dart';
import '../../game/jump_game.dart';
import '../overlays.dart';
import '../style.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.level});
  final LevelInfo level;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final JumpGame _game = JumpGame(
    levelId: widget.level.id,
    settings: const GameSettings(),
    callbacks: GameCallbacks(onLevelComplete: _saveRun, onTrapDiscovered: _discover),
  );

  Future<void> _discover(TileCode t) async => (await Progress.load()).discover(t.code);

  Future<void> _saveRun(RunResult r) async {
    final p = await Progress.load();
    final stars = Progress.starsFor(
      timeMs: r.timeMs,
      deaths: r.deaths,
      parTimeMs: _game.level.parTimeMs,
      deathTarget: _game.level.deathTarget,
    );
    await p.record(r.levelId, widget.level.index, timeMs: r.timeMs, deaths: r.deaths, stars: stars);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_game.overlays.isActive(GameOverlays.pause) || _game.result != null) {
          Navigator.of(context).pop();
        } else {
          _game.pauseGame();
        }
      },
      child: Scaffold(
        backgroundColor: Ui.ink,
        body: GameWidget<JumpGame>(
          game: _game,
          autofocus: true,
          loadingBuilder: (_) => const Center(child: PxText('...', 14)),
          errorBuilder: (_, e) => Center(child: PxText('LEVEL FAILED TO LOAD\n$e', 8, align: TextAlign.center)),
          overlayBuilderMap: {
            GameOverlays.hud: (_, g) => Hud(game: g),
            GameOverlays.controls: (_, g) => Controls(game: g),
            GameOverlays.death: (_, g) => DeathOverlay(game: g),
            GameOverlays.pause: (ctx, g) => PauseOverlay(game: g, onQuit: () => Navigator.of(ctx).pop()),
            GameOverlays.levelComplete: (ctx, g) => LevelCompleteOverlay(
              game: g,
              levelIndex: widget.level.index,
              onMenu: () => Navigator.of(ctx).pop(),
              onNext: _nextLevel(ctx),
            ),
          },
        ),
      ),
    );
  }

  VoidCallback? _nextLevel(BuildContext ctx) {
    final i = widget.level.index + 1;
    if (i >= levelCatalog.length) return null;
    return () =>
        Navigator.of(ctx)
            .pushReplacement(PageRouteBuilder<void>(pageBuilder: (_, _, _) => GameScreen(level: levelCatalog[i])));
  }
}
