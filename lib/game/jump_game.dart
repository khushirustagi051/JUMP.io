import 'dart:convert';
import 'dart:math' as math;

import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../contracts/audio.dart';
import '../contracts/game_contract.dart';
import 'level/level_data.dart';
import 'side/scene.dart';
import 'render/world_renderer.dart';
import 'side/side_renderer.dart';
import 'art/art_renderer.dart';
import 'world/world.dart';

/// The game: loads a level, runs [GameWorld] at a fixed 120 Hz and draws it
/// with [SideRenderer]. Menus and overlays are Flutter widgets in the app.
class JumpGame extends FlameGame with KeyboardEvents implements JumpGameApi {
  JumpGame({required this.levelId, required this.settings, required this.callbacks});

  @override
  final String levelId;
  final GameSettings settings;
  final GameCallbacks callbacks;

  static const double _step = 1 / 120;

  /// Build with --dart-define=SHOW_FPS=true to show frame stats in the HUD.
  static const showFps = bool.fromEnvironment('SHOW_FPS');
  final ValueNotifier<String> fpsText = ValueNotifier('');
  double _fpsTime = 0, _renderUs = 0;
  int _fpsFrames = 0;

  late final LevelData level;
  late final GameWorld sim;
  final WorldRenderer _renderer = makeWorldRenderer();
  bool _loaded = false;

  double _acc = 0;
  double _elapsed = 0;
  double _camY = 0, _camX = 0;
  bool _camSnap = true;
  double _shake = 0;
  double _finishDelay = -1;
  Music? _music;

  /// The track for the zone the player is in.
  Music get music => _music ?? Music.level;
  final math.Random _rng = math.Random(7);

  final _deaths = ValueNotifier<int>(0);
  final _elapsedMs = ValueNotifier<int>(0);
  final _heightM = ValueNotifier<int>(0);
  final _progress = ValueNotifier<double>(0);
  final _zone = ValueNotifier<String>('');
  final _lastDeathCause = ValueNotifier<DeathCause?>(null);
  final _charging = ValueNotifier<bool>(false);
  RunResult? _result;
  List<double> _marks = const [];

  @override
  ValueListenable<int> get deaths => _deaths;
  @override
  ValueListenable<int> get elapsedMs => _elapsedMs;
  @override
  ValueListenable<int> get heightM => _heightM;
  @override
  ValueListenable<double> get progress => _progress;
  @override
  List<double> get checkpointMarks => _marks;
  @override
  ValueListenable<String> get zoneName => _zone;
  @override
  ValueListenable<DeathCause?> get lastDeathCause => _lastDeathCause;
  @override
  double get lastFallScreens => _loaded ? sim.fallScreens : 0;
  @override
  ValueListenable<bool> get charging => _charging;
  @override
  RunResult? get result => _result;

  @override
  Future<void> onLoad() async {
    final json = await rootBundle.loadString('assets/levels/$levelId.json');
    level = LevelData.fromJson(jsonDecode(json) as Map<String, dynamic>);
    sim = GameWorld(level)
      ..onSfx = GameAudio.play
      ..onDie = _onDie
      ..onDeathShown = _onDeathShown
      ..onCheckpoint = _onCheckpoint
      ..onFinish = _onFinish
      ..onTrap = _onTrap
      ..onLand = _onLand;
    final span = level.start.y - level.finish.y;
    _marks = [for (final c in level.checkpoints) ((level.start.y - c.y) / span).clamp(0.0, 1.0)];
    _loaded = true;
    overlays.add(GameOverlays.hud);
    overlays.add(GameOverlays.controls);
  }

  // ------------------------------------------------------------ events

  void _onDie(DeathCause cause) {
    _deaths.value++;
    if (settings.screenShakeEnabled) _shake = 0.3;
    if (settings.hapticsEnabled) HapticFeedback.heavyImpact();
  }

  void _onDeathShown() {
    final cause = sim.deathCause ?? DeathCause.fell;
    _lastDeathCause.value = cause;
    callbacks.onDeath?.call(cause, _deaths.value);
    overlays
      ..remove(GameOverlays.controls)
      ..add(GameOverlays.death);
  }

  void _onCheckpoint(int i) {
    callbacks.onCheckpoint?.call(i);
  }

  void _onTrap(TileCode t) {
    callbacks.onTrapDiscovered?.call(t);
  }

  void _onLand(double fall) {
    if (fall > 40 && settings.hapticsEnabled) HapticFeedback.lightImpact();
  }

  void _onFinish() {
    _result = RunResult(
      levelId: levelId,
      timeMs: _elapsed.round(),
      deaths: _deaths.value,
      checkpointsUsed: sim.checkpointIndex + 1,
    );
    _finishDelay = 1.4;
  }

  // -------------------------------------------------------------- loop

  @override
  void update(double dt) {
    super.update(dt);
    if (!_loaded) return;
    dt = math.min(dt, 0.1);
    _acc += dt;
    while (_acc >= _step) {
      sim.step(_step);
      _acc -= _step;
    }
    if (!sim.finished) _elapsed += dt * 1000;
    if (_finishDelay > 0) {
      _finishDelay -= dt;
      if (_finishDelay <= 0) {
        overlays.remove(GameOverlays.controls);
        overlays.add(GameOverlays.levelComplete);
        callbacks.onLevelComplete?.call(_result!);
      }
    }
    if (_shake > 0) _shake -= dt;
    if (showFps) {
      _fpsTime += dt;
      _fpsFrames++;
      if (_fpsTime >= 0.5) {
        fpsText.value =
            'FPS ${(_fpsFrames / _fpsTime).round()}  DRAW ${(_renderUs / _fpsFrames / 1000).toStringAsFixed(1)}MS';
        _fpsTime = 0;
        _fpsFrames = 0;
        _renderUs = 0;
      }
    }

    final h = sim.hero;
    _elapsedMs.value = _elapsed.round();
    _heightM.value = math.max(0, ((level.start.y - h.y) / LevelData.cell).round());
    final total = math.sqrt(math.pow(level.finish.x - level.start.x, 2) + math.pow(level.finish.y - level.start.y, 2));
    final left = math.sqrt(math.pow(level.finish.x - h.x, 2) + math.pow(level.finish.y - h.y, 2));
    _progress.value = total == 0 ? 1 : (1 - left / total).clamp(0.0, 1.0);
    _charging.value = h.charging;

    // Camera: frame the room the hero is in, one screen at a time, with a quick ease.
    // Works in every direction: the camera follows the room, left, right, up or down.
    final (viewW, viewH) = SideRenderer.viewFor(size.toSize());
    final room = sim.room;
    final r = level.rooms[room];
    // Frame the room, then lean towards the hero so moving down (or across)
    // moves the view too.
    final hy = h.y - Phys.height / 2, hx = h.x;
    final tx = r.left - (viewW - LevelData.width) / 2 + (hx - (r.left + LevelData.width / 2)) * 0.2;
    final ty = r.top - (viewH - LevelData.roomHeight) / 2 + (hy - (r.top + LevelData.roomHeight / 2)) * 0.35;
    // Never lean past the edges of the map.
    final margin = (viewH - LevelData.roomHeight) / 2;
    final tyc = math.min(ty, level.mapBottom + margin - viewH);
    final side = (viewW - LevelData.width) / 2;
    final txc = tx
        .clamp(level.mapLeft - side, math.max(level.mapLeft - side, level.mapRight + side - viewW))
        .toDouble();
    if (_camSnap) {
      _camX = txc;
      _camY = tyc;
      _camSnap = false;
    } else {
      final ease = math.min(1.0, dt * 6);
      _camX = (txc - _camX).abs() < 0.5 ? txc : _camX + (txc - _camX) * ease;
      _camY = (tyc - _camY).abs() < 0.5 ? tyc : _camY + (tyc - _camY) * ease;
    }
    _zone.value = sim.biomeOf(room).name.toUpperCase();

    // The music darkens as you climb into each new zone.
    final music = switch (level.rooms[room].biome) {
      'ruins' || 'blue' || 'clock' => Music.ruins,
      // The golden sanctum is calm and hopeful: that's the lie.
      'gold' => Music.menu,
      'rot' => Music.depths,
      'depths' => Music.depths,
      _ => Music.level,
    };
    if (music != _music) {
      _music = music;
      GameAudio.playMusic(music);
    }
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    if (!_loaded) return;
    final sw = showFps ? (Stopwatch()..start()) : null;
    final screen = size.toSize();
    final (viewW, viewH) = SideRenderer.viewFor(screen);
    final top = _camY - 50, bottom = _camY + viewH + 50;
    final leftX = _camX - 60, rightX = _camX + viewW + 60;
    bool visible(double y, double h) => y + h > top && y < bottom;
    bool visibleX(double x, double w) => x + w > leftX && x < rightX;

    final plats = [
      for (final p in sim.platViews())
        if (visible(p.y, p.h + 40) && visibleX(p.x, p.w)) p,
    ];
    final room = sim.room;
    final r = level.rooms[room];
    final scene = SideScene(
      biome: sim.biomeOf(room),
      seed: room * 13 + 5,
      time: sim.time,
      camY: _camY,
      camX: _camX,
      walls: true,
      roomLeft: r.left,
      wallLeft: !level.hasRoom(r.rx - 1, r.ry),
      wallRight: !level.hasRoom(r.rx + 1, r.ry),
      plats: plats,
      decor: [
        for (final d in sim.decor)
          if (visible(d.y - 30, 30)) d,
      ],
      splats: sim.splats,
      corpses: sim.corpses(),
      dust: sim.dustViews(),
      gibs: sim.gibViews(),
      hero: sim.heroView(),
      banner: sim.banner,
      gravityZones: [for (final z in level.zones) (z.x, z.y, z.w, z.h)],
      flags: [
        for (final f in sim.fakeFlags)
          if (f.state < 2) (f.marker.x - 1, f.marker.y),
        (level.finish.x - 1, level.finish.y),
      ],
    );
    final s = _shake > 0 ? 2.0 : 0.0;
    _renderer.render(
      canvas,
      screen,
      scene,
      shakeX: s == 0 ? 0 : (_rng.nextInt(5) - 2).toDouble(),
      shakeY: s == 0 ? 0 : (_rng.nextInt(5) - 2).toDouble(),
    );
    if (sw != null) _renderUs += sw.elapsedMicroseconds;
  }

  @override
  void onRemove() {
    _renderer.dispose();
    GameAudio.stopMusic();
    super.onRemove();
  }

  // ------------------------------------------------------------- input

  @override
  KeyEventResult onKeyEvent(KeyEvent event, Set<LogicalKeyboardKey> keysPressed) {
    if (!_loaded) return KeyEventResult.ignored;
    bool any(List<LogicalKeyboardKey> keys) => keys.any(keysPressed.contains);
    setLeft(any([LogicalKeyboardKey.arrowLeft, LogicalKeyboardKey.keyA]));
    setRight(any([LogicalKeyboardKey.arrowRight, LogicalKeyboardKey.keyD]));
    final jump = any([LogicalKeyboardKey.space, LogicalKeyboardKey.arrowUp, LogicalKeyboardKey.keyW]);
    if (jump && !sim.jumpHeld) jumpPress();
    if (!jump && sim.jumpHeld) jumpRelease();
    if (event is KeyDownEvent && sim.deathShown && event.logicalKey == LogicalKeyboardKey.enter) {
      retryFromCheckpoint();
    }
    return KeyEventResult.handled;
  }

  @override
  void setLeft(bool down) {
    if (_loaded) sim.left = down;
  }

  @override
  void setRight(bool down) {
    if (_loaded) sim.right = down;
  }

  @override
  void jumpPress() {
    if (_loaded) sim.jumpHeld = true;
  }

  @override
  void jumpRelease() {
    if (_loaded) sim.jumpHeld = false;
  }

  // ----------------------------------------------------------- control

  @override
  void pauseGame() {
    if (!_loaded || sim.finished) return;
    sim
      ..left = false
      ..right = false
      ..jumpHeld = false;
    overlays.add(GameOverlays.pause);
    pauseEngine();
  }

  @override
  void resumeGame() {
    overlays.remove(GameOverlays.pause);
    resumeEngine();
  }

  /// From the pause menu: give up this attempt (counts as a death) and go
  /// back to the last checkpoint. The way out of any stuck situation.
  void retryFromPause() {
    if (!_loaded || sim.finished) return;
    overlays.remove(GameOverlays.pause);
    resumeEngine();
    if (!sim.dead) _deaths.value++;
    retryFromCheckpoint();
  }

  /// Leaving the app pauses the game.
  @override
  void lifecycleStateChange(AppLifecycleState state) {
    super.lifecycleStateChange(state);
    if (state != AppLifecycleState.resumed && _loaded && !sim.finished && !overlays.isActive(GameOverlays.pause)) {
      pauseGame();
    }
  }

  @override
  void retryFromCheckpoint() {
    if (!_loaded) return;
    sim.retry();
    overlays
      ..remove(GameOverlays.death)
      ..add(GameOverlays.controls);
    _camSnap = true;
  }

  @override
  void restartLevel() {
    if (!_loaded) return;
    sim.restart();
    _deaths.value = 0;
    _elapsed = 0;
    _result = null;
    _finishDelay = -1;
    _lastDeathCause.value = null;
    overlays
      ..remove(GameOverlays.death)
      ..remove(GameOverlays.levelComplete)
      ..remove(GameOverlays.pause)
      ..add(GameOverlays.controls);
    _camSnap = true;
    resumeEngine();
  }
}
