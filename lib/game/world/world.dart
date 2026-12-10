import 'dart:math' as math;

import '../../contracts/audio.dart';
import '../../contracts/game_contract.dart';
import '../level/level_data.dart';
import '../side/biome.dart';
import '../side/px.dart';
import '../side/scene.dart';

/// Tuning, in low-res pixels and seconds. One grid cell is 15 px.
abstract final class Phys {
  static const double gravity = 900;
  static const double maxFall = 430;
  static const double walk = 85;

  /// Walking speeds up and slows down smoothly (px/s per second).
  static const double walkAccel = 650;
  static const double walkDecel = 900;

  /// Jump speed at zero and full charge. Full charge rises about 80 px
  /// (5 cells); a tap hops about 12 px.
  static const double minJump = 150;
  static const double maxJump = 380;

  /// Sideways speed of a jump; a full jump covers about 6 cells across.
  static const double airX = 105;
  static const double chargeTime = 0.65;

  /// Steering in the air (px/s per second), up to [airX].
  static const double airAccel = 260;

  /// Wall bounce keeps this much sideways speed.
  static const double bounce = 0.5;

  /// Landing after falling further than this is fatal (11 cells).
  static const double fatalFall = 165;

  static const double halfWidth = 5;
  static const double height = 16;
}

/// A platform in play: its definition, its drawable view and trap state.
class Body {
  Body(this.def, this.view);

  final PlatDef def;
  final Plat view;

  /// Set for the cells of a pattern platform.
  PatternGroup? group;

  bool solid = true;

  /// 0 idle, 1 armed (counting down), 2 triggered.
  int state = 0;
  double timer = 0;
  double slideTarget = 0;

  /// Spikes arming (Delayed Troll target): seconds until they pop up.
  double spikeDelay = -1;

  /// Seconds until a sprung trap puts itself back (0 = not counting), so a
  /// trap can never leave you stuck.
  double rearmIn = 0;

  /// The Betrayal is sliding back home.
  bool returning = false;

  /// The Delayed Troll: the ledge it spiked.
  Body? armed;
  DeathCause? deadly;

  TileCode get code => def.code;
  double get left => def.x + view.slide;
  double get top => def.y;

  /// Solid horizontal range, which shrinks for a Half Gone tile.
  double get solidLeft => code == TileCode.halfGone && state == 2 && view.keepRight ? left + def.w / 2 : left;
  double get solidRight => code == TileCode.halfGone && state == 2 && !view.keepRight ? left + def.w / 2 : left + def.w;
}

class HeroState {
  double x = 0, y = 0, vx = 0, vy = 0;
  bool grounded = true;
  bool charging = false;
  double charge = 0;
  int facing = 1;

  /// Direction chosen while charging (kept if you let go of it first).
  int aimDir = 0;

  /// Highest point (smallest y) since leaving the ground.
  double apexY = 0;
  Body? on;

  /// Seconds left of the landing pose, and of the get-up pose after a respawn.
  double landFor = 0, getUpFor = 0;
}

/// Blood or a body left on a platform. It hides while that platform has
/// dropped or flipped, and moves with it when it slides.
class _Mark {
  _Mark(this.on, this.dx, this.y, this.w, this.drip);
  final Body? on;

  /// x relative to the platform's left edge (or world x with no platform).
  final double dx, y, w, drip;
}

/// The hero's body after a death: falls, then rests where it lands.
class _Corpse {
  _Corpse(this.x, this.y, this.facing);
  double x, y, vy = 0;
  final int facing;
  Body? on;
  double dx = 0;
  bool resting = false;
}

/// A puff of dust kicked up by a jump or a landing.
class _Dust {
  _Dust(this.x, this.y, this.vx, this.vy, this.r);
  double x, y, vx, vy, r, age = 0;
  static const life = 0.45;
}

class _Gib {
  _Gib(this.x, this.y, this.vx, this.vy, this.size, this.kind);
  double x, y, vx, vy;
  final double size;
  final int kind;
  bool resting = false;
}

/// A pattern platform: a run of digit cells that reacts to how it is used,
/// following the level's script for that digit. Every rule fires at most
/// once per attempt, and nothing is random, so the pattern can be learned.
class PatternGroup {
  PatternGroup(this.id, this.cells, this.rules, this.seed);

  final String id;

  /// Left to right.
  final List<Body> cells;
  final List<Map<String, dynamic>> rules;
  final int seed;

  final Set<int> fired = {};
  int landings = 0;
  final Map<int, double> standing = {};

  /// Seconds until a sprung trap resets to its starting state (0 = idle).
  double rearmIn = 0;

  /// (seconds left, rule index) waiting for their delay.
  final List<(double, int)> pending = [];

  /// Drawable segments, kept so the renderer can cache them.
  final Map<String, Plat> views = {};

  double get left => cells.first.def.x;

  int cellAt(double x) => ((x - left) / LevelData.cell).floor().clamp(0, cells.length - 1);

  void reset() {
    fired.clear();
    landings = 0;
    rearmIn = 0;
    standing.clear();
    pending.clear();
  }
}

class FlagState {
  FlagState(this.marker);
  final Marker marker;

  /// 0 standing, 1 celebrating (fake), 2 gone.
  int state = 0;
  double timer = 0;
}

/// The whole simulation. No Flutter, no Flame: it runs in plain tests.
class GameWorld {
  GameWorld(this.level) {
    final rng = Rng(level.id.hashCode & 0xffff);
    for (var i = 0; i < level.plats.length; i++) {
      final d = level.plats[i];
      final trap = d.code == TileCode.safe ? null : d.code;
      final view = Plat(d.x, d.y, d.w, d.h, trap: trap, seed: i + 1);
      bodies.add(Body(d, view));
      if (d.code == TileCode.safe && d.w >= 30 && d.h <= 30) _decorate(d, rng);
    }
    // Group neighbouring cells of the same digit into pattern platforms.
    PatternGroup? open;
    for (final b in bodies) {
      final id = b.def.group;
      if (id == null) continue;
      final prev = open?.cells.last;
      if (open == null || open.id != id || prev!.def.y != b.def.y || prev.def.x + LevelData.cell != b.def.x) {
        open = PatternGroup(id, [], level.patterns[id] ?? const [], groups.length * 17 + 3);
        groups.add(open);
      }
      open.cells.add(b);
      b.group = open;
    }
    for (final m in level.markers) {
      if (m.kind == MarkerKind.fakeFinish) fakeFlags.add(FlagState(m));
      if (m.kind == MarkerKind.checkpoint) decor.add(Decor(DecorKind.lantern, m.x, m.y));
    }
    checkpoints = level.checkpoints;
    spawn = level.start;
    reset();
  }

  final LevelData level;
  final List<Body> bodies = [];
  final List<Decor> decor = [];
  final List<FlagState> fakeFlags = [];
  final List<PatternGroup> groups = [];
  late final List<Marker> checkpoints;
  final List<_Mark> _marks = [];
  final List<_Corpse> _corpses = [];
  final List<_Dust> _dust = [];

  /// Dust puffs: (x, y, radius, opacity).
  List<(double, double, double, double)> dustViews() => [
    for (final d in _dust) (d.x, d.y, d.r * (1 + d.age * 2.2), 0.55 * (1 - d.age / _Dust.life)),
  ];

  void _puff(double x, double y, int n, double spread) {
    final rng = Rng((time * 1000).toInt() + n);
    for (var i = 0; i < n; i++) {
      final side = i.isEven ? 1 : -1;
      _dust.add(
        _Dust(
          x + side * rng.range(1, 4),
          y - rng.range(0, 2),
          side * rng.range(10, spread),
          -rng.range(4, 16),
          rng.range(1.2, 2.4),
        ),
      );
    }
    if (_dust.length > 60) _dust.removeRange(0, _dust.length - 60);
  }

  /// Blood that can be seen right now.
  List<Splat> get splats => [
    for (final m in _marks)
      if (_shown(m.on)) Splat((m.on?.left ?? 0) + m.dx, m.y, m.w, drip: m.drip),
  ];

  /// Bodies of earlier attempts: (x, bottom y, facing).
  List<(double, double, int)> corpses() => [
    for (final c in _corpses)
      if (c.on == null || _shown(c.on)) (c.on == null ? c.x : c.on!.left + c.dx, c.y, c.facing),
  ];

  static bool _shown(Body? b) => b == null || (b.solid && b.view.crumble == 0 && b.view.spin == 0 && !b.view.hidden);

  /// Adds blood on [on] (clipped to its edges), or loose if [on] is null.
  void _bleed(Body? on, double x, double y, double w, {double drip = 0}) {
    if (on != null) {
      final l = math.max(x, on.solidLeft), r = math.min(x + w, on.solidRight);
      if (r - l < 1) return;
      _marks.add(_Mark(on, l - on.left, on.top, r - l, drip));
    } else {
      _marks.add(_Mark(null, x, y, w, drip));
    }
    if (_marks.length > 200) _marks.removeAt(0);
  }

  final List<_Gib> _gibs = [];
  final HeroState hero = HeroState();

  late Marker spawn;
  int checkpointIndex = -1;
  final Set<int> _visited = {};

  /// The room the hero is in (or was last in).
  int room = 0;
  final Set<TileCode> discovered = {};

  double time = 0;
  bool dead = false;
  double deadFor = 0;
  bool deathShown = false;
  DeathCause? deathCause;
  double fallScreens = 0;
  bool finished = false;

  /// In-world text such as "LEVEL COMPLETE!" and how long it stays.
  String? banner;
  double bannerFor = 0;

  /// Seconds the controls stay locked (during the fake celebration).
  double lockFor = 0;

  /// The trap that most recently pulled the floor away.
  DeathCause? _blame;

  // Inputs.
  bool left = false, right = false, jumpHeld = false;

  // Events for the game layer.
  void Function(Sfx sfx)? onSfx;
  void Function(DeathCause cause)? onDie;
  void Function()? onDeathShown;
  void Function(int index)? onCheckpoint;
  void Function()? onFinish;
  void Function(TileCode trap)? onTrap;
  void Function(double fall)? onLand;

  static const double deathFreeze = 0.45;

  // -------------------------------------------------------------- setup

  void _decorate(PlatDef d, Rng rng) {
    if (!rng.chance(0.55)) return;
    final biome = level.rooms[d.room].biome;
    final kinds = switch (biome) {
      'ruins' => const [DecorKind.skull, DecorKind.grave, DecorKind.skull, DecorKind.bush],
      'depths' => const [DecorKind.crystal, DecorKind.skull, DecorKind.crystal, DecorKind.grave],
      _ => const [DecorKind.flowers, DecorKind.mushroom, DecorKind.bush, DecorKind.flowers, DecorKind.sign],
    };
    final kind = kinds[rng.irange(0, kinds.length - 1)];
    decor.add(Decor(kind, d.x + rng.range(6, d.w - 6), d.y, seed: rng.irange(0, 99)));
  }

  /// Puts every trap back and the hero at the active checkpoint.
  void reset() {
    for (final b in bodies) {
      b
        ..solid = true
        ..state = 0
        ..timer = 0
        ..spikeDelay = -1
        ..deadly = null
        ..rearmIn = 0
        ..returning = false
        ..armed = null;
      final v = b.view
        ..trap = b.code == TileCode.safe ? null : b.code
        ..slide = 0
        ..crumble = 0
        ..spin = 0
        ..keepRight = false
        ..spikes = 0;
      if (b.code == TileCode.invisible) {
        // No outline hint after dying: you have to remember where it was.
        v.hidden = true;
      }
      if (b.code == TileCode.spikes) {
        v.spikes = 1;
        b.deadly = DeathCause.spikes;
      }
    }
    for (final f in fakeFlags) {
      f
        ..state = 0
        ..timer = 0;
    }
    for (final g in groups) {
      g.reset();
    }
    hero
      ..x = spawn.x
      ..y = spawn.y
      ..vx = 0
      ..vy = 0
      ..grounded = true
      ..charging = false
      ..charge = 0
      ..apexY = spawn.y
      ..on = null;
    room = spawn.room;
    dead = false;
    deadFor = 0;
    deathShown = false;
    banner = null;
    bannerFor = 0;
    lockFor = 0;
    _blame = null;
    jumpHeld = false;
    left = false;
    right = false;
  }

  /// Back to the very start: checkpoints and blood are forgotten too.
  void restart() {
    spawn = level.start;
    checkpointIndex = -1;
    _visited.clear();
    _marks.clear();
    _corpses.clear();
    _gibs.clear();
    finished = false;
    for (final b in bodies) {
      b.view
        ..found = false
        ..bloody = false;
    }
    reset();
  }

  void retry() {
    _gibs.clear();
    _corpses.clear();
    reset();
    hero.getUpFor = 0.45;
  }

  // --------------------------------------------------------------- step

  double gravityAt(double x, double y) {
    for (final z in level.zones) {
      if (z.contains(x, y - Phys.height / 2)) return level.param('G', 'gravity', 0.5).toDouble();
    }
    return 1;
  }

  void step(double dt) {
    time += dt;
    if (hero.landFor > 0) hero.landFor -= dt;
    if (hero.getUpFor > 0) hero.getUpFor -= dt;
    if (bannerFor > 0) {
      bannerFor -= dt;
      if (bannerFor <= 0) banner = null;
    }
    _updateGibs(dt);
    _updateCorpses(dt);
    for (final d in _dust) {
      d.age += dt;
      d.x += d.vx * dt;
      d.y += d.vy * dt;
      d.vx *= 1 - 3 * dt;
      d.vy *= 1 - 3 * dt;
    }
    _dust.removeWhere((d) => d.age >= _Dust.life);
    _updateTraps(dt);
    _updatePatterns(dt);
    if (dead) {
      deadFor += dt;
      if (!deathShown && deadFor >= deathFreeze) {
        deathShown = true;
        onDeathShown?.call();
      }
      return;
    }
    if (finished) return;
    if (lockFor > 0) lockFor -= dt;
    final locked = lockFor > 0;
    final h = hero;
    final dir = locked ? 0 : (right ? 1 : 0) - (left ? 1 : 0);
    final holding = !locked && jumpHeld;

    // Input.
    if (h.grounded) {
      if (dir != 0) h.facing = dir;
      if (holding) {
        if (!h.charging) {
          onSfx?.call(Sfx.charge);
          h.aimDir = dir;
          final g = h.on?.group;
          if (g != null) _patternEvent(g, 'charge', g.cellAt(h.x));
        }
        if (dir != 0) h.aimDir = dir;
        h.charging = true;
        h.charge = math.min(1, h.charge + dt / Phys.chargeTime);
        h.vx = 0;
      } else if (h.charging) {
        final v = Phys.minJump + (Phys.maxJump - Phys.minJump) * h.charge;
        final jumpDir = dir != 0 ? dir : h.aimDir;
        final from = h.on?.group;
        if (from != null) _patternEvent(from, 'jump', from.cellAt(h.x));
        h
          ..vy = -v
          ..vx = jumpDir * Phys.airX
          ..charging = false
          ..charge = 0
          ..grounded = false
          ..apexY = h.y
          ..on = null;
        _puff(h.x, h.y, 4, 25);
        onSfx?.call(Sfx.jump);
      } else {
        // Ease towards walking speed (or to a stop) instead of snapping.
        final target = dir * Phys.walk;
        final rate = (target == 0 || target.sign != h.vx.sign) && h.vx != 0 ? Phys.walkDecel : Phys.walkAccel;
        final d = target - h.vx;
        final step = rate * dt;
        h.vx = d.abs() <= step ? target : h.vx + step * d.sign;
      }
    } else if (dir != 0) {
      // A little steering in the air.
      h.facing = dir;
      h.vx = (h.vx + dir * Phys.airAccel * dt).clamp(-Phys.airX, Phys.airX);
    }

    // Gravity.
    final gMul = gravityAt(h.x, h.y);
    if (gMul < 1) _discover(TileCode.gravity);
    if (gMul < 1 && !h.grounded) _blame ??= DeathCause.gravity;
    h.vy = math.min(Phys.maxFall, h.vy + Phys.gravity * gMul * dt);

    final r0 = level.roomIndexAt(h.x, h.y - Phys.height / 2);
    if (r0 >= 0) room = r0;
    _moveX(dt);
    _moveY(dt);
    final ri = level.roomIndexAt(h.x, h.y - Phys.height / 2);
    if (ri >= 0) room = ri;
    if (dead) return;

    if (!h.grounded) h.apexY = math.min(h.apexY, h.y);
    final g = h.grounded ? h.on?.group : null;
    if (g != null) {
      _patternTimed(g, g.cellAt(h.x), h.vx.sign.toInt(), dt);
    }
    _checkBetrayals();
    _checkDeadly();
    if (dead) return;
    _checkMarkers();

    // Falling out of the bottom of the map is fatal.
    if (level.roomIndexAt(h.x, h.y - Phys.height / 2) < 0 && h.y > level.rooms[room].bottom + 90) {
      _die(_blame ?? DeathCause.fell, fall: h.y - h.apexY);
    }
  }

  bool _overlapsX(double l, double r) => hero.x + Phys.halfWidth > l && hero.x - Phys.halfWidth < r;

  void _moveX(double dt) {
    final h = hero;
    if (h.vx == 0) return;
    h.x += h.vx * dt;
    var hit = false;
    // The edges of the map are walls; between neighbouring rooms you pass through.
    final r = level.rooms[room];
    if (h.x - Phys.halfWidth < r.left && !level.hasRoom(r.rx - 1, r.ry)) {
      h.x = r.left + Phys.halfWidth;
      hit = true;
    } else if (h.x + Phys.halfWidth > r.right && !level.hasRoom(r.rx + 1, r.ry)) {
      h.x = r.right - Phys.halfWidth;
      hit = true;
    }
    for (final b in bodies) {
      if (b.code != TileCode.wall || !b.solid) continue;
      final top = b.top, bottom = b.top + b.def.h;
      if (h.y <= top + 0.5 || h.y - Phys.height >= bottom) continue;
      if (!_overlapsX(b.left, b.left + b.def.w)) continue;
      h.x = h.vx > 0 ? b.left - Phys.halfWidth : b.left + b.def.w + Phys.halfWidth;
      hit = true;
    }
    if (hit) {
      if (h.grounded) {
        h.vx = 0;
      } else {
        h.vx = -h.vx * Phys.bounce;
        onSfx?.call(Sfx.bump);
      }
    }
  }

  void _moveY(double dt) {
    final h = hero;
    final prevBottom = h.y, prevTop = h.y - Phys.height;
    h.y += h.vy * dt;

    if (h.vy < 0) {
      // Bonk on the underside of walls.
      for (final b in bodies) {
        if (b.code != TileCode.wall || !b.solid) continue;
        final bottom = b.top + b.def.h;
        if (prevTop >= bottom - 0.01 && h.y - Phys.height < bottom && _overlapsX(b.left, b.left + b.def.w)) {
          h.y = bottom + Phys.height;
          h.vy = 0;
          onSfx?.call(Sfx.bump);
        }
      }
    }

    Body? landed;
    if (h.vy >= 0) {
      for (final b in bodies) {
        if (!b.solid) continue;
        if (prevBottom > b.top + 0.5 || h.y < b.top) continue;
        if (!_overlapsX(b.solidLeft, b.solidRight)) continue;
        if (landed == null || b.top < landed.top) landed = b;
      }
    }

    final was = h.grounded;
    if (landed != null) {
      h
        ..y = landed.top
        ..vy = 0
        ..grounded = true
        ..on = landed;
      if (!was) _landOn(landed);
    } else {
      h
        ..grounded = false
        ..on = null;
      if (was) {
        h
          ..apexY = h.y
          ..charging = false
          ..charge = 0;
      }
    }
  }

  void _landOn(Body b) {
    final h = hero;
    final fall = h.y - h.apexY;
    h.vx = 0;
    if (b.deadly != null && b.view.spikes > 0.5) {
      _die(b.deadly!, fall: 0);
      return;
    }
    if (fall > Phys.fatalFall) {
      _die(_blame ?? DeathCause.fell, fall: fall);
      return;
    }
    onSfx?.call(fall > 100 ? Sfx.heavyLand : Sfx.land);
    onLand?.call(fall);
    if (fall > 20) h.landFor = 0.14;
    if (fall > 12) _puff(h.x, h.y, fall > 90 ? 10 : 6, fall > 90 ? 55 : 35);
    // A long drop knocks you off balance for a moment.
    if (fall > 100) {
      h.landFor = 0.32;
      lockFor = math.max(lockFor, 0.22);
    }
    if (!b.code.isTrap) _blame = null;

    switch (b.code) {
      case TileCode.fakeConfidence:
        if (b.state == 0) {
          b
            ..state = 1
            ..timer = level.param('C', 'delayMs', 350) / 1000;
        }
      case TileCode.halfGone:
        if (b.state == 0) {
          b
            ..state = 1
            ..timer = level.param('H', 'delayMs', 300) / 1000;
          // The half you are standing on is the half that goes.
          b.view.keepRight = h.x < b.left + b.def.w / 2;
        }
      case TileCode.spinCycle:
        if (b.state == 0) {
          b
            ..state = 1
            ..timer = level.param('R', 'pushAfterMs', 400) / 1000;
        }
      case TileCode.invisible:
        if (b.view.hidden) {
          b.view.hidden = false;
          _discover(TileCode.invisible);
        }
        _blame = null;
      case TileCode.delayedTroll:
        if (b.state == 0) {
          b.state = 2;
          _armAbove(b);
        }
        _blame = null;
      case TileCode.pattern:
        final g = b.group!;
        _patternEvent(g, 'land', g.cellAt(h.x));
        g.landings++;
      default:
        break;
    }
  }

  // ----------------------------------------------------- pattern platforms

  /// Fires every rule of [g] that matches this event (docs/LEVEL_FORMAT.md).
  void _patternEvent(PatternGroup g, String when, int cell, {int dir = 0}) {
    for (var i = 0; i < g.rules.length; i++) {
      final r = g.rules[i];
      if (g.fired.contains(i) || r['when'] != when) continue;
      if (!_ruleMatches(g, r, cell)) continue;
      if (r['first'] == true && g.landings > 0) continue;
      final rd = r['dir'] as num?;
      if (rd != null && rd.toInt() != dir) continue;
      _fire(g, i);
    }
  }

  /// "stand" (for ms on the cells) and "walk" (in dir, for ms) rules.
  void _patternTimed(PatternGroup g, int cell, int walkDir, double dt) {
    for (var i = 0; i < g.rules.length; i++) {
      final r = g.rules[i];
      final when = r['when'];
      if (g.fired.contains(i) || (when != 'stand' && when != 'walk')) continue;
      var ok = _ruleMatches(g, r, cell);
      if (when == 'walk') {
        final rd = (r['dir'] as num?)?.toInt();
        ok = ok && walkDir != 0 && (rd == null || rd == walkDir);
      }
      if (!ok) {
        g.standing[i] = 0;
        continue;
      }
      final t = (g.standing[i] ?? 0) + dt;
      g.standing[i] = t;
      if (t * 1000 >= ((r['ms'] as num?) ?? (when == 'walk' ? 150 : 600))) _fire(g, i);
    }
  }

  bool _ruleMatches(PatternGroup g, Map<String, dynamic> r, int cell) {
    final cells = (r['cells'] as List?)?.cast<num>();
    if (cells != null && !cells.any((c) => c.toInt() == cell)) return false;
    final after = r['after'] as num?;
    if (after != null && !g.fired.contains(after.toInt())) return false;
    return true;
  }

  void _fire(PatternGroup g, int i) {
    g.fired.add(i);
    g.pending.add((((g.rules[i]['delayMs'] as num?) ?? 0) / 1000, i));
  }

  void _act(PatternGroup g, Map<String, dynamic> r) {
    // "group": act on another Long Game platform (e.g. the one you jump to).
    final other = r['group'] as String?;
    if (other != null) {
      final rest = Map<String, dynamic>.of(r)..remove('group');
      if (rest['cells'] != null && rest['target'] == null) rest.remove('cells');
      for (final o in groups.where((x) => x.id == other)) {
        _act(o, rest);
      }
      return;
    }
    final targets =
        ((r['target'] ?? r['cells']) as List?)?.cast<num>().map((n) => n.toInt()) ??
        List.generate(g.cells.length, (i) => i);
    for (final t in targets) {
      if (t < 0 || t >= g.cells.length) continue;
      final b = g.cells[t];
      switch (r['do']) {
        case 'drop':
          if (!b.solid) continue;
          b
            ..solid = false
            ..state = 2;
          b.view.trap = TileCode.fakeConfidence;
          if (identical(hero.on, b)) _blame = DeathCause.halfGone;
        case 'spikes':
          if (b.deadly != null) continue;
          b
            ..deadly = DeathCause.delayedTroll
            ..spikeDelay = 0.01;
        case 'restore':
          b
            ..solid = true
            ..state = 0
            ..deadly = null
            ..spikeDelay = -1;
          b.view
            ..trap = TileCode.pattern
            ..crumble = 0
            ..spikes = 0;
      }
    }
    if (r['do'] == 'drop') onSfx?.call(Sfx.crumble);
    // Never a dead end: a sprung trap resets after a moment, same pattern again.
    if (r['do'] == 'drop' || r['do'] == 'spikes') g.rearmIn = 2.6;
    _discover(TileCode.pattern);
  }

  void _updatePatterns(double dt) {
    for (final g in groups) {
      if (g.rearmIn > 0) {
        g.rearmIn -= dt;
        if (g.rearmIn <= 0) _rearm(g);
      }
      if (g.pending.isEmpty) continue;
      final due = <int>[];
      for (var k = g.pending.length - 1; k >= 0; k--) {
        final (left, i) = g.pending[k];
        if (left - dt <= 0) {
          due.add(i);
          g.pending.removeAt(k);
        } else {
          g.pending[k] = (left - dt, i);
        }
      }
      for (final i in due.reversed) {
        _act(g, g.rules[i]);
      }
    }
  }

  void _rearm(PatternGroup g) {
    for (final b in g.cells) {
      b
        ..solid = true
        ..state = 0
        ..deadly = null
        ..spikeDelay = -1;
      b.view
        ..trap = TileCode.pattern
        ..crumble = 0
        ..spikes = 0;
    }
    g.reset();
  }

  /// Everything to draw for the platforms (pattern platforms are drawn as
  /// whole segments, not cell by cell).
  List<Plat> platViews() {
    final out = <Plat>[];
    for (final b in bodies) {
      if (b.group != null) continue;
      if (!b.solid && b.view.crumble >= 1 && b.code != TileCode.halfGone) continue;
      out.add(b.view);
    }
    for (final g in groups) {
      final n = g.cells.length;
      var i = 0;
      while (i < n) {
        final c = g.cells[i];
        if (!c.solid) {
          if (c.view.crumble < 1) out.add(c.view);
          i++;
          continue;
        }
        final sp = c.view.spikes, bl = c.view.bloody;
        var j = i;
        while (j + 1 < n &&
            g.cells[j + 1].solid &&
            g.cells[j + 1].view.spikes == sp &&
            g.cells[j + 1].view.bloody == bl) {
          j++;
        }
        final d = c.def;
        final p = g.views.putIfAbsent(
          '$i-$j-$sp-$bl',
          () => Plat(d.x, d.y, (j - i + 1) * LevelData.cell, d.h, trap: TileCode.pattern, seed: g.seed + i),
        );
        p
          ..spikes = sp
          ..bloody = bl;
        out.add(p);
        i = j + 1;
      }
    }
    return out;
  }

  /// Delayed Troll: spikes pop up on the nearest ledge above.
  void _armAbove(Body d) {
    final reach = level.param('D', 'aheadPx', 90).toDouble();
    final cx = d.left + d.def.w / 2;
    Body? best;
    var bestScore = double.infinity;
    for (final b in bodies) {
      if (identical(b, d) || b.code == TileCode.wall) continue;
      final dy = d.top - b.top;
      if (dy < 5 || dy > reach) continue;
      final dx = (b.left + b.def.w / 2 - cx).abs();
      if (dx > 80) continue;
      // Nearest ledge above, preferring the one most directly overhead.
      final score = dy * 4 + dx;
      if (score < bestScore) {
        best = b;
        bestScore = score;
      }
    }
    if (best != null) {
      best
        ..spikeDelay = 0.5
        ..deadly = DeathCause.delayedTroll;
      d
        ..armed = best
        ..rearmIn = 3.5;
    }
  }

  void _updateTraps(double dt) {
    for (final b in bodies) {
      final v = b.view;
      if (b.rearmIn > 0) {
        b.rearmIn -= dt;
        if (b.rearmIn <= 0) _restore(b);
      }
      if (b.spikeDelay >= 0) {
        b.spikeDelay -= dt;
        if (b.spikeDelay < 0) {
          b.spikeDelay = -1;
          onSfx?.call(Sfx.spikes);
          _discover(TileCode.delayedTroll);
        }
      }
      if (b.deadly == DeathCause.delayedTroll && b.spikeDelay < 0 && v.spikes < 1) {
        v.spikes = math.min(1, v.spikes + dt * 7);
      }
      switch (b.state) {
        case 1:
          b.timer -= dt;
          if (b.timer <= 0) _trigger(b);
        case 2:
          if (b.code == TileCode.betrayal) {
            final d = b.slideTarget - v.slide;
            final stepPx = 260 * dt;
            v.slide = d.abs() <= stepPx ? b.slideTarget : v.slide + stepPx * d.sign;
            if (b.returning && v.slide == 0) {
              b
                ..state = 0
                ..returning = false;
            }
          } else if (b.code == TileCode.spinCycle) {
            b.timer += dt;
            v.spin = math.min(math.pi, b.timer / 0.35 * math.pi);
            if (b.timer > 1.6) {
              b
                ..state = 0
                ..solid = true;
              v.spin = 0;
            }
          } else if (b.code != TileCode.delayedTroll) {
            v.crumble = math.min(1, v.crumble + dt * 1.6);
          }
        default:
          break;
      }
    }
    for (final f in fakeFlags) {
      if (f.state == 2) {
        // The floor comes back (and the flag with it) after a while.
        f.timer -= dt;
        if (f.timer <= 0) {
          f.state = 0;
          for (final b in bodies) {
            if ((b.top - f.marker.y).abs() < 1 && f.marker.x >= b.left && f.marker.x <= b.left + b.def.w) _restore(b);
          }
        }
        continue;
      }
      if (f.state != 1) continue;
      f.timer -= dt;
      if (f.timer <= 0) {
        f
          ..state = 2
          ..timer = 3.0;
        banner = null;
        lockFor = 0;
        for (final b in bodies) {
          if ((b.top - f.marker.y).abs() < 1 && f.marker.x >= b.left && f.marker.x <= b.left + b.def.w) {
            b
              ..state = 2
              ..solid = false;
            if (b.code != TileCode.wall) b.view.trap = TileCode.fakeConfidence;
          }
        }
        _blame = DeathCause.fakeFinish;
        _discover(TileCode.fakeFinish);
        onSfx?.call(Sfx.rumble);
      }
    }
  }

  /// Puts a sprung trap back as it was.
  void _restore(Body b) {
    b.rearmIn = 0;
    switch (b.code) {
      case TileCode.betrayal:
        b
          ..slideTarget = 0
          ..returning = true;
      case TileCode.delayedTroll:
        final a = b.armed;
        if (a != null && a.code != TileCode.spikes) {
          a
            ..deadly = null
            ..spikeDelay = -1;
          a.view.spikes = 0;
        }
        b
          ..armed = null
          ..state = 0;
      default:
        b
          ..solid = true
          ..state = 0
          ..timer = 0;
        b.view
          ..crumble = 0
          ..keepRight = false
          ..trap = b.code == TileCode.safe ? null : b.code;
    }
  }

  void _trigger(Body b) {
    b.state = 2;
    b.timer = 0;
    if (b.code == TileCode.fakeConfidence || b.code == TileCode.halfGone) b.rearmIn = 3.0;
    final standing = identical(hero.on, b);
    switch (b.code) {
      case TileCode.fakeConfidence:
        b.solid = false;
        if (standing) _blame = DeathCause.fakeConfidence;
        onSfx?.call(Sfx.crumble);
      case TileCode.halfGone:
        if (standing) _blame = DeathCause.halfGone;
        onSfx?.call(Sfx.crumble);
      case TileCode.spinCycle:
        b.solid = false;
        if (standing) _blame = DeathCause.spinCycle;
        onSfx?.call(Sfx.trap);
      default:
        break;
    }
    _discover(b.code);
  }

  void _discover(TileCode t) {
    if (discovered.add(t)) onTrap?.call(t);
  }

  void _checkBetrayals() {
    final h = hero;
    if (h.grounded) return;
    final trigger = level.param('B', 'triggerPx', 36).toDouble();
    for (final b in bodies) {
      if (b.code != TileCode.betrayal || b.state != 0) continue;
      final l = b.left, r = b.left + b.def.w;
      final dx = h.x < l ? l - h.x : (h.x > r ? h.x - r : 0.0);
      final dy = b.top - h.y;
      if (dx > trigger || dy < -4 || dy > 50) continue;
      // Slide away from the hero, or the other way if there is no room.
      final away = h.x < l + b.def.w / 2 ? 1 : -1;
      final rm = level.rooms[b.def.room];
      double target(int d) => (d * (b.def.w + 8)).clamp(rm.left - b.def.x, rm.right - b.def.x - b.def.w);
      var t = target(away);
      if (t.abs() < b.def.w * 0.7) {
        final other = target(-away);
        if (other.abs() > t.abs()) t = other;
      }
      b
        ..state = 2
        ..slideTarget = t
        ..rearmIn = 3.0;
      _blame = DeathCause.betrayal;
      _discover(TileCode.betrayal);
      onSfx?.call(Sfx.slide);
    }
  }

  void _checkDeadly() {
    final h = hero;
    for (final b in bodies) {
      final cause = b.deadly;
      if (cause == null || b.view.spikes < 0.5) continue;
      final top = b.top - 5;
      if (h.y > top && h.y - Phys.height < b.top + b.def.h && _overlapsX(b.left + 1, b.left + b.def.w - 1)) {
        _die(cause, fall: 0);
        return;
      }
    }
  }

  void _checkMarkers() {
    final h = hero;
    bool touching(Marker m, double reach) => (h.x - m.x).abs() < reach && h.y <= m.y + 1 && h.y >= m.y - 34;

    for (var i = 0; i < checkpoints.length; i++) {
      if (_visited.contains(i) || !h.grounded) continue;
      if (touching(checkpoints[i], 10)) {
        checkpointIndex = i;
        _visited.add(i);
        spawn = checkpoints[i];
        banner = 'CHECKPOINT';
        bannerFor = 1.2;
        onSfx?.call(Sfx.checkpoint);
        onCheckpoint?.call(i);
      }
    }
    for (final f in fakeFlags) {
      if (f.state == 0 && touching(f.marker, 9)) {
        f
          ..state = 1
          ..timer = 1.0;
        banner = 'LEVEL COMPLETE!';
        bannerFor = 1.0;
        lockFor = 1.0;
        h
          ..charging = false
          ..charge = 0;
        onSfx?.call(Sfx.fakeFinish);
      }
    }
    if (touching(level.finish, 9)) {
      finished = true;
      h
        ..charging = false
        ..charge = 0
        ..vx = 0;
      banner = 'LEVEL COMPLETE!';
      bannerFor = 999;
      onSfx?.call(Sfx.levelComplete);
      onFinish?.call();
    }
  }

  // --------------------------------------------------------------- death

  void _die(DeathCause cause, {required double fall}) {
    if (dead) return;
    final h = hero;
    dead = true;
    deadFor = 0;
    deathCause = cause;
    if (cause == DeathCause.spikes) _discover(TileCode.spikes);
    fallScreens = fall / LevelData.roomHeight;
    h.charging = false;
    _spawnGibs(h.x, h.y - 8, fall);
    final rng = Rng(_marks.length * 31 + time.toInt());
    final on = h.on;
    if (on != null) {
      _bleed(on, h.x - 8, h.y, 16, drip: rng.range(2, 10));
      _bleed(on, h.x - 14 + rng.range(0, 6), h.y, 6);
      _bleed(on, h.x + 6, h.y, rng.range(3, 8), drip: rng.range(0, 6));
    }
    // Leave the body (unless it fell into the void).
    _corpses.clear();
    if (h.y < level.rooms[room].bottom + 40) _corpses.add(_Corpse(h.x, h.y, h.facing));
    for (final b in bodies) {
      if (b.deadly != null && b.view.spikes > 0.5 && _overlapsX(b.left, b.left + b.def.w)) b.view.bloody = true;
    }
    onSfx?.call(Sfx.splat);
    onDie?.call(cause);
  }

  void _spawnGibs(double x, double y, double fall) {
    final rng = Rng(time.hashCode & 0xffff);
    final power = 1 + math.min(1.5, fall / 200);
    _gibs.clear();
    for (var i = 0; i < 26; i++) {
      final kind = i < 2 ? 0 : (i < 4 ? 1 : (i < 5 ? 2 : 3));
      final size = kind == 3 ? rng.range(1, 2.6).floorToDouble() : rng.range(3, 5.6).floorToDouble();
      final a = rng.range(math.pi * 1.05, math.pi * 1.95);
      final s = rng.range(40, 150) * power;
      _gibs.add(_Gib(x + rng.range(-3, 3), y + rng.range(-4, 4), math.cos(a) * s, math.sin(a) * s, size, kind));
    }
  }

  void _updateCorpses(double dt) {
    for (final c in _corpses) {
      if (c.resting) {
        // If its platform gives way, it falls again.
        final on = c.on;
        if (on == null || _shown(on)) continue;
        c
          ..resting = false
          ..x = on.left + c.dx
          ..on = null;
      }
      final prev = c.y;
      c.vy = math.min(500, c.vy + 700 * dt);
      c.y += c.vy * dt;
      if (c.y > level.mapBottom + 200) {
        c.resting = true;
        continue;
      }
      for (final b in bodies) {
        if (!b.solid || prev > b.top + 0.5 || c.y < b.top) continue;
        if (c.x < b.solidLeft || c.x > b.solidRight) continue;
        c
          ..y = b.top
          ..vy = 0
          ..resting = true
          ..on = b
          ..dx = c.x - b.left;
        break;
      }
    }
  }

  void _updateGibs(double dt) {
    for (final g in _gibs) {
      if (g.resting) continue;
      final prev = g.y + g.size;
      g.vy = math.min(500, g.vy + 700 * dt);
      g.x += g.vx * dt;
      g.y += g.vy * dt;
      if (g.x < level.mapLeft || g.x > level.mapRight - g.size) {
        g.vx = -g.vx * 0.4;
        g.x = g.x.clamp(level.mapLeft, level.mapRight - g.size);
      }
      if (g.vy <= 0) continue;
      for (final b in bodies) {
        if (!b.solid || prev > b.top + 0.5 || g.y + g.size < b.top) continue;
        if (g.x + g.size <= b.solidLeft || g.x >= b.solidRight) continue;
        g.y = b.top - g.size;
        if (g.vy > 120 && g.kind != 3) {
          g.vy = -g.vy * 0.3;
          g.vx *= 0.6;
        } else {
          g.resting = true;
          if (g.kind == 3) _bleed(b, g.x - 1, b.top, g.size + 2);
        }
        break;
      }
    }
  }

  // -------------------------------------------------------------- views

  List<Gib> gibViews() => [for (final g in _gibs) Gib(g.x, g.y, g.size, g.kind)];

  HeroView? heroView() {
    if (dead) return null;
    final h = hero;
    final HeroPose pose;
    if (finished) {
      pose = HeroPose.victory;
    } else if (h.grounded) {
      pose = h.charging
          ? HeroPose.charge
          : h.getUpFor > 0
          ? HeroPose.getUp
          : h.landFor > 0
          ? HeroPose.land
          : (h.vx != 0 ? HeroPose.walk : HeroPose.idle);
    } else if (h.vy < -70) {
      pose = HeroPose.jump;
    } else if (h.vy < 70) {
      pose = HeroPose.apex;
    } else {
      pose = h.y - h.apexY > 110 ? HeroPose.fallLong : HeroPose.fall;
    }
    return HeroView(h.x, h.y, pose: pose, facing: h.facing, charge: h.charge);
  }

  Biome biomeOf(int roomIndex) => biomeNamed(level.rooms[roomIndex].biome);

  static Biome biomeNamed(String name) => switch (name) {
    'ruins' || 'blue' => Biome.ruins,
    'clock' => Biome.clock,
    'gold' => Biome.gold,
    'rot' => Biome.rot,
    'depths' => Biome.depths,
    _ => Biome.meadow,
  };
}
