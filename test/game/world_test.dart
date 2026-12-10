import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jump/contracts/game_contract.dart';
import 'package:jump/game/level/level_data.dart';
import 'package:jump/game/world/world.dart';

const _air = '........................';

/// A room of 12 rows from a map of row -> text (24 characters).
List<String> _room(Map<int, String> rows) => [for (var r = 0; r < 12; r++) rows[r] ?? _air];

LevelData _level(List<List<String>> rooms, {Map<String, dynamic>? patterns}) => LevelData.fromJson({
  'id': 't',
  'name': 't',
  'minTimeMs': 1,
  'parTimeMs': 2,
  'deathTarget': 1,
  'patterns': ?patterns,
  'rooms': [
    for (final g in rooms) {'grid': g},
  ],
});

/// Ground at row 11 (y 165) with the start at column 2 and a finish far away.
final _ground = {10: '..P.....................', 11: '========================'};
final _top = _room({1: '......................E.', 2: '....................===='});

void _run(GameWorld w, double seconds) {
  for (var i = 0; i < (seconds * 120).round(); i++) {
    w.step(1 / 120);
  }
}

void main() {
  test('stands still on the ground at the start', () {
    final w = GameWorld(_level([_room(_ground), _top]));
    _run(w, 1);
    expect(w.hero.grounded, isTrue);
    expect(w.hero.y, 165);
    expect(w.dead, isFalse);
  });

  test('a full charge jumps about 5 cells high and lands safely', () {
    final w = GameWorld(_level([_room(_ground), _top]));
    _run(w, 0.2);
    w.jumpHeld = true;
    _run(w, 0.8);
    expect(w.hero.charging, isTrue);
    w.jumpHeld = false;
    var apex = w.hero.y;
    for (var i = 0; i < 240; i++) {
      w.step(1 / 120);
      if (w.hero.y < apex) apex = w.hero.y;
    }
    expect(165 - apex, inInclusiveRange(75, 85));
    expect(w.hero.grounded, isTrue);
  });

  test('walk over, charge, and land on a ledge 3 cells up', () {
    final w = GameWorld(
      _level([
        _room({..._ground, 8: '....===.................'}),
        _top,
      ]),
    );
    w.right = true;
    _run(w, 0.55);
    w.right = false;
    w.jumpHeld = true;
    _run(w, 0.7);
    w.jumpHeld = false;
    _run(w, 1.5);
    expect(w.hero.y, 120);
  });

  test('a direction pressed while charging aims the jump, even if released first', () {
    final w = GameWorld(_level([_room(_ground), _top]));
    _run(w, 0.2);
    w.jumpHeld = true;
    _run(w, 0.2);
    w.right = true;
    _run(w, 0.1);
    w.right = false;
    _run(w, 0.2);
    final x0 = w.hero.x;
    w.jumpHeld = false;
    _run(w, 1.2);
    expect(w.hero.x, greaterThan(x0 + 30));
  });

  test('you can steer a little in the air', () {
    final w = GameWorld(_level([_room(_ground), _top]));
    _run(w, 0.2);
    w.jumpHeld = true;
    _run(w, 0.7);
    w.jumpHeld = false;
    _run(w, 0.05);
    final x0 = w.hero.x;
    w.left = true;
    _run(w, 0.6);
    expect(w.hero.x, lessThan(x0 - 15));
  });

  test('walking into spikes kills', () {
    final w = GameWorld(
      _level([
        _room({10: '..P.....................', 11: '===========^^^^^^^^^^^^^'}),
        _top,
      ]),
    );
    w.right = true;
    _run(w, 4);
    expect(w.dead, isTrue);
    expect(w.deathCause, DeathCause.spikes);
  });

  test('a long fall is fatal, the death is announced, and retry respawns', () {
    final w = GameWorld(_level([_room(_ground), _top]));
    var shown = false;
    w.onDeathShown = () => shown = true;
    w.hero
      ..y = -100
      ..apexY = -100
      ..grounded = false;
    _run(w, 2);
    expect(w.dead, isTrue);
    expect(w.deathCause, DeathCause.fell);
    expect(shown, isTrue);
    expect(w.splats, isNotEmpty);
    w.retry();
    expect(w.dead, isFalse);
    expect(w.hero.y, 165);
  });

  test('Fake Confidence collapses under you and is blamed', () {
    final w = GameWorld(
      _level([
        _room(_ground),
        _room({1: '......................E.', 2: '....................====', 11: '....CCC.................'}),
      ]),
    );
    final c = w.bodies.firstWhere((b) => b.code == TileCode.fakeConfidence);
    w.hero
      ..x = 80
      ..y = -30
      ..apexY = -30
      ..grounded = false;
    _run(w, 0.3);
    expect(w.hero.on, same(c));
    _run(w, 2);
    expect(c.solid, isFalse);
    expect(w.dead, isTrue, reason: 'fell 180 px after the collapse');
    expect(w.deathCause, DeathCause.fakeConfidence);
  });

  test('The Betrayal slides away from a jump', () {
    final w = GameWorld(
      _level([
        _room({..._ground, 8: '....BBB.................'}),
        _top,
      ]),
    );
    final b = w.bodies.firstWhere((b) => b.code == TileCode.betrayal);
    w.right = true;
    _run(w, 0.55);
    w.right = false;
    w.jumpHeld = true;
    _run(w, 0.7);
    w.jumpHeld = false;
    _run(w, 1.5);
    expect(b.view.slide, isNot(0));
    expect(w.hero.y, 165, reason: 'fell back to the ground');
  });

  group('a Long Game platform follows its script', () {
    // Cells 0-5 at columns 8-13, row 8 (y 120). Right half: x 105..135.
    final patterns = {
      '1': [
        {
          'when': 'land',
          'first': true,
          'cells': [3, 4, 5],
          'do': 'drop',
          'target': [3, 4, 5],
          'delayMs': 150,
        },
        {
          'when': 'walk',
          'dir': 1,
          'cells': [0, 1, 2],
          'do': 'spikes',
          'target': [3, 4, 5],
        },
      ],
    };
    LevelData level() => _level([
      _room({..._ground, 8: '........111111..........'}),
      _top,
    ], patterns: patterns);
    void dropOn(GameWorld w, double x) {
      w.hero
        ..x = x
        ..y = 110
        ..apexY = 110
        ..grounded = false;
      _run(w, 0.2);
    }

    test('1st try: landing on the right half drops it', () {
      final w = GameWorld(level());
      dropOn(w, 180);
      _run(w, 0.4);
      expect(w.hero.y, greaterThan(121), reason: 'fell through');
      expect(w.groups.single.cells[4].solid, isFalse);
      expect(w.groups.single.cells[0].solid, isTrue);
    });

    test('2nd try: landing left then walking right raises spikes', () {
      final w = GameWorld(level());
      dropOn(w, 130);
      expect(w.hero.y, 120);
      w.right = true;
      _run(w, 1.5);
      expect(w.dead, isTrue);
      expect(w.deathCause, DeathCause.delayedTroll);
    });

    test('3rd try: landing left then hopping right is safe', () {
      final w = GameWorld(level());
      dropOn(w, 130);
      w.jumpHeld = true;
      _run(w, 0.05);
      w.right = true;
      _run(w, 0.1);
      w.jumpHeld = false;
      _run(w, 0.05);
      w.right = false;
      _run(w, 1);
      expect(w.dead, isFalse);
      expect(w.hero.y, 120);
      expect(w.hero.x, greaterThan(165), reason: 'on the right half');
      _run(w, 1);
      expect(w.dead, isFalse);
      expect(w.groups.single.cells[4].solid, isTrue);
    });
  });

  test('a death leaves a body, and blood vanishes with a platform that drops', () {
    final w = GameWorld(
      _level([
        _room(_ground),
        _room({1: '......................E.', 2: '....................====', 11: '....CCC.................'}),
      ]),
    );
    final c = w.bodies.firstWhere((b) => b.code == TileCode.fakeConfidence);
    w.hero
      ..x = 80
      ..y = -30
      ..apexY = -30
      ..grounded = false;
    _run(w, 2.5);
    expect(w.dead, isTrue);
    expect(w.corpses(), hasLength(1), reason: 'the body stays');
    expect(w.splats, isNotEmpty);
    w.retry();
    // Bleed on the collapsing platform, then let it go.
    w.hero
      ..x = 80
      ..y = -30
      ..apexY = -30
      ..grounded = false;
    _run(w, 0.2);
    _run(w, 1.0);
    expect(c.solid, isFalse);
    for (final s in w.splats) {
      expect(s.y, isNot(c.top), reason: 'no blood floating where the platform was');
    }
  });

  test('a sprung Long Game trap resets, so it is never a dead end', () {
    final w = GameWorld(
      _level(
        [
          _room({..._ground, 8: '........111111..........'}),
          _top,
        ],
        patterns: {
          '1': [
            {
              'when': 'land',
              'first': true,
              'cells': [3, 4, 5],
              'do': 'drop',
              'target': [3, 4, 5],
            },
          ],
        },
      ),
    );
    w.hero
      ..x = 180
      ..y = 110
      ..apexY = 110
      ..grounded = false;
    _run(w, 0.5);
    expect(w.groups.single.cells[4].solid, isFalse);
    _run(w, 3);
    expect(w.groups.single.cells[4].solid, isTrue, reason: 're-armed');
    expect(w.groups.single.fired, isEmpty);
  });

  test('sprung traps put themselves back (no dead ends)', () {
    final w = GameWorld(
      _level([
        _room({..._ground, 8: '....HHHH....CCC....BBB..'}),
        _top,
      ]),
    );
    final h = w.bodies.firstWhere((b) => b.code == TileCode.halfGone);
    final c = w.bodies.firstWhere((b) => b.code == TileCode.fakeConfidence);
    final b = w.bodies.firstWhere((b) => b.code == TileCode.betrayal);
    // Land on the Half Gone ledge, then on the collapsing one.
    w.hero
      ..x = 75
      ..y = 110
      ..apexY = 110
      ..grounded = false;
    _run(w, 0.8);
    expect(h.state, 2);
    w.hero
      ..x = 195
      ..y = 110
      ..apexY = 110
      ..grounded = false;
    _run(w, 0.8);
    expect(c.solid, isFalse);
    // Fly past the Betrayal so it slides.
    w.hero
      ..x = 330
      ..y = 100
      ..apexY = 100
      ..grounded = false;
    _run(w, 0.4);
    expect(b.view.slide, isNot(0));
    _run(w, 4);
    expect(h.state, 0, reason: 'Half Gone back');
    expect(c.solid, isTrue, reason: 'collapsed ledge back');
    expect(b.view.slide, 0, reason: 'Betrayal slid home');
  });

  test('only the latest body is kept, and it goes on retry', () {
    final w = GameWorld(_level([_room(_ground), _top]));
    for (var i = 0; i < 2; i++) {
      w.hero
        ..y = -100
        ..apexY = -100
        ..grounded = false;
      _run(w, 2);
      expect(w.dead, isTrue);
      expect(w.corpses(), hasLength(1));
      w.retry();
      expect(w.corpses(), isEmpty);
    }
  });

  test('ground that crumbles when you charge a jump, but not when you walk', () {
    LevelData lvl() => _level(
      [
        _room({..._ground, 8: '........33333...........'}),
        _top,
      ],
      patterns: {
        '3': [
          {'when': 'charge', 'do': 'drop', 'delayMs': 150},
        ],
      },
    );
    // Charging on it: the ground gives way.
    var w = GameWorld(lvl());
    w.hero
      ..x = 150
      ..y = 110
      ..apexY = 110
      ..grounded = false;
    _run(w, 0.3);
    expect(w.hero.y, 120);
    w.jumpHeld = true;
    _run(w, 0.4);
    expect(w.groups.single.cells.every((c) => !c.solid), isTrue);
    // Walking across and off it: nothing happens.
    w = GameWorld(lvl());
    w.hero
      ..x = 130
      ..y = 110
      ..apexY = 110
      ..grounded = false;
    _run(w, 0.3);
    w.right = true;
    _run(w, 1);
    expect(w.groups.single.cells.every((c) => c.solid), isTrue);
  });

  test('jumping from a ledge drops the platform you jump to; walking off does not', () {
    LevelData lvl() => _level(
      [
        _room({..._ground, 4: '....33333...............', 8: '...........22222........'}),
        _top,
      ],
      patterns: {
        '3': [
          {'when': 'jump', 'do': 'drop', 'group': '2'},
        ],
      },
    );
    // Jump: the ledge you stand on holds, the one you jump to drops.
    var w = GameWorld(lvl());
    w.hero
      ..x = 120
      ..y = 50
      ..apexY = 50
      ..grounded = false;
    _run(w, 0.3);
    expect(w.hero.y, 60);
    w.jumpHeld = true;
    _run(w, 0.15);
    w.jumpHeld = false;
    _run(w, 0.1);
    final ledge = w.groups.firstWhere((g) => g.id == '3');
    final target = w.groups.firstWhere((g) => g.id == '2');
    expect(ledge.cells.every((c) => c.solid), isTrue, reason: 'your own ledge holds');
    expect(target.cells.every((c) => !c.solid), isTrue, reason: 'the platform you jump to drops');
    // Walk off: the platform below stays.
    w = GameWorld(lvl());
    w.hero
      ..x = 120
      ..y = 50
      ..apexY = 50
      ..grounded = false;
    _run(w, 0.3);
    w.right = true;
    _run(w, 1.2);
    expect(w.groups.firstWhere((g) => g.id == '2').cells.every((c) => c.solid), isTrue);
    expect(w.hero.y, 120, reason: 'landed on it');
  });

  test('every level file parses', () {
    for (final f in Directory('assets/levels').listSync().whereType<File>()) {
      final level = LevelData.fromJson(jsonDecode(f.readAsStringSync()) as Map<String, dynamic>);
      final w = GameWorld(level);
      _run(w, 0.5);
      expect(w.hero.grounded, isTrue, reason: f.path);
    }
  });
}
