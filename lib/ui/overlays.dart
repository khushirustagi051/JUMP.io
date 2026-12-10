import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../content/death_messages.dart';
import '../contracts/audio.dart';
import '../contracts/game_contract.dart';
import '../contracts/levels.dart';
import '../data/progress.dart';
import '../game/jump_game.dart';
import 'style.dart';

// ------------------------------------------------------------------ HUD

class Hud extends StatelessWidget {
  const Hud({super.key, required this.game});
  final JumpGame game;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const SkullIcon(),
                const SizedBox(width: 10),
                ValueListenableBuilder(valueListenable: game.deaths, builder: (_, d, _) => PxText('$d', 14)),
                const SizedBox(width: 18),
                ValueListenableBuilder(
                  valueListenable: game.zoneName,
                  builder: (_, z, _) => PxText(z, 7, color: Ui.dim),
                ),
                const Spacer(),
                ValueListenableBuilder(
                  valueListenable: game.heightM,
                  builder: (_, h, _) => PxText('$h M', 14, color: Ui.gold),
                ),
                const Spacer(),
                ValueListenableBuilder(
                  valueListenable: game.elapsedMs,
                  builder: (_, ms, _) => PxText(formatTime(ms), 9, color: Ui.dim),
                ),
                const SizedBox(width: 16),
                GestureDetector(
                  onTap: game.pauseGame,
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      border: Border.all(color: const Color(0x99F4F0EA), width: 1.4),
                      shape: BoxShape.circle,
                      color: const Color(0x55000000),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 3,
                          height: 11,
                          decoration: BoxDecoration(color: Ui.white, borderRadius: BorderRadius.circular(1.5)),
                        ),
                        const SizedBox(width: 5),
                        Container(
                          width: 3,
                          height: 11,
                          decoration: BoxDecoration(color: Ui.white, borderRadius: BorderRadius.circular(1.5)),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (JumpGame.showFps) ...[
              const SizedBox(height: 6),
              ValueListenableBuilder(
                valueListenable: game.fpsText,
                builder: (_, t, _) => PxText(t, 7, color: Ui.gold),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// -------------------------------------------------------------- controls

class Controls extends StatelessWidget {
  const Controls({super.key, required this.game});
  final JumpGame game;

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.sizeOf(context).height;
    final small = (h * 0.21).clamp(60.0, 92.0);
    final big = (h * 0.29).clamp(80.0, 124.0);
    return Align(
      alignment: Alignment.bottomCenter,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _Pad(label: '<', size: small, onChange: game.setLeft),
              const SizedBox(width: 12),
              _Pad(label: '>', size: small, onChange: game.setRight),
              const Spacer(),
              ValueListenableBuilder(
                valueListenable: game.charging,
                builder: (_, held, _) => _Pad(
                  label: held ? 'HOLD' : 'JUMP',
                  size: big,
                  held: held,
                  onChange: (down) => down ? game.jumpPress() : game.jumpRelease(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A button that reports press and release (for holding).
class _Pad extends StatefulWidget {
  const _Pad({required this.label, required this.size, required this.onChange, this.held = false});
  final String label;
  final double size;
  final bool held;
  final void Function(bool down) onChange;

  @override
  State<_Pad> createState() => _PadState();
}

class _PadState extends State<_Pad> {
  int _pointers = 0;

  void _set(int delta) {
    final was = _pointers > 0;
    setState(() => _pointers = (_pointers + delta).clamp(0, 9));
    final now = _pointers > 0;
    if (was != now) {
      if (now) HapticFeedback.selectionClick();
      widget.onChange(now);
    }
  }

  @override
  Widget build(BuildContext context) {
    final down = _pointers > 0 || widget.held;
    final long = widget.label.length > 1;
    return Listener(
      onPointerDown: (_) => _set(1),
      onPointerUp: (_) => _set(-1),
      onPointerCancel: (_) => _set(-1),
      child: Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          gradient: RadialGradient(
            colors: down ? const [Color(0x66FFD27A), Color(0x33FFD27A)] : const [Color(0x40FFFFFF), Color(0x1A000000)],
          ),
          shape: BoxShape.circle,
          border: Border.all(color: down ? Ui.gold : const Color(0x88F4F0EA), width: 1.6),
          boxShadow: down ? const [BoxShadow(color: Color(0x66FFD27A), blurRadius: 18)] : null,
        ),
        child: Center(
          child: long
              ? PxText(widget.label, 9, color: down ? Ui.gold : Ui.white)
              : Icon(
                  widget.label == '<' ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
                  size: widget.size * 0.62,
                  color: down ? Ui.gold : const Color(0xE6F4F0EA),
                ),
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------- death

class DeathOverlay extends StatefulWidget {
  const DeathOverlay({super.key, required this.game});
  final JumpGame game;

  @override
  State<DeathOverlay> createState() => _DeathOverlayState();
}

class _DeathOverlayState extends State<DeathOverlay> {
  static String? _previous;
  late final String _message;
  late final DateTime _shownAt;

  @override
  void initState() {
    super.initState();
    final cause = widget.game.lastDeathCause.value ?? DeathCause.fell;
    _message = pickDeathMessage(cause, previous: _previous);
    _previous = _message;
    _shownAt = DateTime.now();
  }

  void _retry() {
    // Ignore the tap that was still on the screen as you died.
    if (DateTime.now().difference(_shownAt).inMilliseconds < 350) return;
    GameAudio.play(Sfx.uiTap);
    widget.game.retryFromCheckpoint();
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    final fall = g.lastFallScreens;
    final detail = fall >= 0.5
        ? 'FELL ${fall.toStringAsFixed(fall < 2 ? 1 : 0)} SCREENS  ·  DEATH #${g.deaths.value}'
        : 'DEATH #${g.deaths.value}';
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _retry,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xDD07060F), Color(0x8807060F), Color(0x0007060F)],
                stops: [0.0, 0.36, 0.55],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  const SizedBox(height: 64),
                  const PxText('SPLAT.', 34, color: Ui.blood, align: TextAlign.center, height: 1),
                  const SizedBox(height: 22),
                  PxText(_message.toUpperCase(), 12, align: TextAlign.center, height: 1.7),
                  const SizedBox(height: 16),
                  PxText(detail, 8, color: Ui.dim, align: TextAlign.center),
                  const Spacer(),
                  const PxText('TAP TO TRY AGAIN', 12, color: Ui.gold, align: TextAlign.center),
                  const SizedBox(height: 28),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------- pause

class PauseOverlay extends StatefulWidget {
  const PauseOverlay({super.key, required this.game, required this.onQuit});
  final JumpGame game;
  final VoidCallback onQuit;

  @override
  State<PauseOverlay> createState() => _PauseOverlayState();
}

class _PauseOverlayState extends State<PauseOverlay> {
  bool _sound = GameAudio.sfxVolume > 0;

  Future<void> _toggleSound() async {
    final on = !_sound;
    setState(() => _sound = on);
    GameAudio.sfxVolume = on ? 1 : 0;
    GameAudio.musicVolume = on ? 0.4 : 0;
    if (on) {
      GameAudio.playMusic(widget.game.music);
    } else {
      GameAudio.stopMusic();
    }
    (await Progress.load()).setSound(on);
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    return Container(
      color: const Color(0xCC07060F),
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const PxText('PAUSED', 24, color: Ui.gold, align: TextAlign.center),
                const SizedBox(height: 28),
                Row(
                  children: [
                    Expanded(child: PxButton('RESUME', primary: true, onTap: g.resumeGame)),
                    const SizedBox(width: 14),
                    Expanded(child: PxButton('CHECKPOINT', onTap: g.retryFromPause)),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(child: PxButton('RESTART', onTap: g.restartLevel)),
                    const SizedBox(width: 14),
                    Expanded(child: PxButton(_sound ? 'SOUND ON' : 'SOUND OFF', onTap: _toggleSound)),
                    const SizedBox(width: 14),
                    Expanded(child: PxButton('QUIT', onTap: widget.onQuit)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// -------------------------------------------------------- level complete

class LevelCompleteOverlay extends StatefulWidget {
  const LevelCompleteOverlay({
    super.key,
    required this.game,
    required this.levelIndex,
    required this.onMenu,
    this.onNext,
  });

  final JumpGame game;
  final int levelIndex;
  final VoidCallback onMenu;
  final VoidCallback? onNext;

  @override
  State<LevelCompleteOverlay> createState() => _LevelCompleteOverlayState();
}

class _LevelCompleteOverlayState extends State<LevelCompleteOverlay> {
  bool _nextBuilt = false;

  @override
  void initState() {
    super.initState();
    _checkNext();
  }

  Future<void> _checkNext() async {
    final i = widget.levelIndex + 1;
    if (i >= levelCatalog.length) return;
    try {
      jsonDecode(await rootBundle.loadString('assets/levels/${levelCatalog[i].id}.json'));
      if (mounted) setState(() => _nextBuilt = true);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    final r = g.result!;
    final stars = Progress.starsFor(
      timeMs: r.timeMs,
      deaths: r.deaths,
      parTimeMs: g.level.parTimeMs,
      deathTarget: g.level.deathTarget,
    );
    return Container(
      color: const Color(0xCC07060F),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const PxText('LEVEL', 26, color: Ui.gold, align: TextAlign.center),
                    const PxText('COMPLETE', 26, color: Ui.gold, align: TextAlign.center),
                    const SizedBox(height: 10),
                    const PxText('(FOR REAL THIS TIME)', 8, color: Ui.dim, align: TextAlign.center),
                    const SizedBox(height: 22),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < 3; i++)
                          Container(
                            margin: const EdgeInsets.symmetric(horizontal: 6),
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              color: i < stars ? Ui.gold : Ui.locked,
                              borderRadius: BorderRadius.circular(13),
                              boxShadow: i < stars ? const [BoxShadow(color: Color(0x66FFD27A), blurRadius: 12)] : null,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    PxText('TIME    ${formatTime(r.timeMs)}', 11, align: TextAlign.center),
                    const SizedBox(height: 12),
                    PxText('DEATHS  ${r.deaths}', 11, align: TextAlign.center),
                  ],
                ),
              ),
              const SizedBox(width: 36),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.onNext != null && _nextBuilt) ...[
                      PxButton('NEXT LEVEL', primary: true, onTap: widget.onNext!),
                      const SizedBox(height: 14),
                    ],
                    PxButton('PLAY AGAIN', onTap: g.restartLevel),
                    const SizedBox(height: 14),
                    PxButton('MENU', onTap: widget.onMenu),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
