import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jump/contracts/game_contract.dart';
import 'package:jump/game/level/level_data.dart';
import 'package:jump/game/world/world.dart';

LevelData _level(List<String> grid) => LevelData.fromJson({
      'id': 't',
      'name': 't',
      'minTimeMs': 1,
      'parTimeMs': 2,
      'deathTarget': 1,
      'rooms': [
        {'grid': grid},
      ],
    });

/// 20 rows: [top] rows of air, then [rest], padded to 20.
List<String> _room(Map<int, String> rows) => [for (var r = 0; r < 20; r++) rows[r] ?? '............'];

void _run(GameWorld w, double seconds) {
  for (var i = 0; i < (seconds * 120).round(); i++) {
    w.step(1 / 120);
  }
}

void main() {
  test('stands still on the ground at the start', () {
    final w = GameWorld(_level(_room({0: '..E.........', 1: '============', 18: '.P..........', 19: '============'})));
    _run(w, 1);
    expect(w.hero.grounded, isTrue);
    expect(w.hero.y, 285);
    expect(w.dead, isFalse);
  });

  test('a full charge jumps about 5 cells high and lands safely', () {
    final w = GameWorld(_level(_room({0: '..E.........', 1: '============', 18: '.P..........', 19: '============'})));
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
    final height = 285 - apex;
    expect(height, inInclusiveRange(75, 85));
    expect(w.hero.grounded, isTrue);
    expect(w.dead, isFalse);
  });

  test('walk over, charge, and land on a ledge 3 cells up', () {
    final w = GameWorld(_level(_room({0: '..E.........', 1: '============', 16: '....===.....', 18: '.P..........', 19: '============'})));
    w.right = true;
    _run(w, 1.1);
    w.right = false;
    w.jumpHeld = true;
    _run(w, 0.7);
    w.jumpHeld = false;
    _run(w, 1.5);
    expect(w.hero.grounded, isTrue);
    expect(w.hero.y, 240);
  });

  test('walking into spikes kills', () {
    final w = GameWorld(_level(_room({0: '..E.........', 1: '============', 18: '.P..........', 19: '=========^^^'})));
    w.right = true;
    _run(w, 4);
    expect(w.dead, isTrue);
    expect(w.deathCause, DeathCause.spikes);
  });

  test('a long fall is fatal and the death overlay is announced', () {
    final w = GameWorld(_level(_room({0: '..E.........', 1: '============', 18: '.P..........', 19: '============'})));
    var shown = false;
    w.onDeathShown = () => shown = true;
    w.hero
      ..y = 40
      ..apexY = 40
      ..grounded = false;
    _run(w, 2);
    expect(w.dead, isTrue);
    expect(w.deathCause, DeathCause.fell);
    expect(shown, isTrue);
    expect(w.splats, isNotEmpty);
    w.retry();
    expect(w.dead, isFalse);
    expect(w.hero.y, 285);
  });

  test('Fake Confidence collapses under you and is blamed', () {
    final w = GameWorld(_level(_room({0: '..E.........', 1: '============', 7: '....CCC.....', 18: '.P..........', 19: '============'})));
    final c = w.bodies.firstWhere((b) => b.code == TileCode.fakeConfidence);
    w.hero
      ..x = 80
      ..y = 85
      ..apexY = 85
      ..grounded = false;
    _run(w, 0.4);
    expect(w.hero.on, same(c));
    _run(w, 2);
    expect(c.solid, isFalse);
    expect(w.dead, isTrue, reason: 'fell 165+ px after the collapse');
    expect(w.deathCause, DeathCause.fakeConfidence);
  });

  test('The Betrayal slides away from a jump', () {
    final w = GameWorld(_level(_room({0: '..E.........', 1: '============', 16: '....BBB.....', 18: '.P..........', 19: '============'})));
    final b = w.bodies.firstWhere((b) => b.code == TileCode.betrayal);
    w.right = true;
    _run(w, 1.1);
    w.right = false;
    w.jumpHeld = true;
    _run(w, 0.7);
    w.jumpHeld = false;
    _run(w, 1.5);
    expect(b.view.slide, isNot(0));
    expect(w.hero.y, 285, reason: 'fell back to the ground');
  });

  test('the sandbox level parses and its markers sit on platforms', () {
    final json = jsonDecode(File('assets/levels/level_00.json').readAsStringSync()) as Map<String, dynamic>;
    final level = LevelData.fromJson(json);
    final w = GameWorld(level);
    _run(w, 0.5);
    expect(w.hero.grounded, isTrue);
    expect(level.checkpoints.length, 2);
  });
}
