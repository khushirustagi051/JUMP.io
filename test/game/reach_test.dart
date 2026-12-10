// Verifies the jump-reach table in docs/LEVEL_FORMAT.md (without steering).
import 'package:flutter_test/flutter_test.dart';
import 'package:jump/game/level/level_data.dart';
import 'package:jump/game/world/world.dart';

/// Can the hero get from a ledge onto one [up] rows higher, [gap] empty cells
/// to the right? Tries every charge level.
bool reachable(int up, int gap) {
  final rows = List.filled(12, '........................');
  rows[11] = '===.....................';
  rows[10] = 'P.......................';
  final target = 11 - up;
  final row = rows[target].split('');
  for (var c = 3 + gap; c < 3 + gap + 4; c++) {
    row[c] = '=';
  }
  rows[target] = row.join();
  final level = LevelData.fromJson({
    'id': 't',
    'name': 't',
    'minTimeMs': 1,
    'parTimeMs': 2,
    'deathTarget': 1,
    'rooms': [
      {'grid': rows},
      {
        'grid': [
          for (var r = 0; r < 12; r++)
            r == 1
                ? '......................E.'
                : (r == 2 ? '....................====' : '........................'),
        ],
      },
    ],
  });
  for (var charge = 0.0; charge <= 1.0001; charge += 0.02) {
    final w = GameWorld(level);
    final goal = w.bodies.firstWhere((b) => b.top == target * LevelData.cell && b.def.x > 40);
    w.hero
      ..x = 3 * LevelData.cell + 4
      ..charging = true
      ..charge = charge;
    w.right = true;
    for (var i = 0; i < 240 && !w.dead; i++) {
      w.step(1 / 120);
      if (w.hero.grounded && identical(w.hero.on, goal)) return true;
      if (i > 2) w.right = false;
    }
  }
  return false;
}

void main() {
  const table = {0: 5, 1: 5, 2: 5, 3: 4, 4: 3, 5: 1};
  table.forEach((up, gap) {
    test('$up rows up: a $gap-cell gap is reachable', () => expect(reachable(up, gap), isTrue));
  });
  test('6 rows up is out of reach', () => expect(reachable(6, 0), isFalse));
}
