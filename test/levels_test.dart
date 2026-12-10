// Checks every assets/levels/*.json against docs/LEVEL_FORMAT.md.
// Run with: flutter test test/levels_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jump/game/level/level_data.dart';

const _biomes = {'meadow', 'ruins', 'depths'};
const _solid = {'=', '#', 'B', 'H', 'C', 'R', 'I', 'D', '^', '1', '2', '3', '4', '5', '6', '7', '8', '9'};

void main() {
  final dir = Directory('assets/levels');
  final files = dir.existsSync()
      ? (dir.listSync().whereType<File>().where((f) => f.path.endsWith('.json')).toList()
        ..sort((a, b) => a.path.compareTo(b.path)))
      : <File>[];

  test('level folder exists', () => expect(dir.existsSync(), isTrue));

  for (final file in files) {
    final name = file.uri.pathSegments.last.replaceAll('.json', '');
    group(name, () {
      late Map<String, dynamic> level;

      setUpAll(() {
        level = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      });

      test('has the required fields with the right types', () {
        expect(level['id'], name, reason: 'id must equal the file name');
        expect(level['name'], isA<String>());
        for (final k in ['minTimeMs', 'parTimeMs', 'deathTarget']) {
          expect(level[k], isA<int>(), reason: k);
        }
        expect(level['minTimeMs'] as int, lessThan(level['parTimeMs'] as int));
        expect(level['rooms'], isA<List>());
        expect(level['rooms'] as List, isNotEmpty);
      });

      test('every room is ${LevelData.rows} rows of ${LevelData.cols} known characters', () {
        final rooms = (level['rooms'] as List).cast<Map>();
        for (var i = 0; i < rooms.length; i++) {
          final biome = rooms[i]['biome'] ?? level['biome'] ?? 'meadow';
          expect(_biomes.contains(biome), isTrue, reason: 'room $i has unknown biome $biome');
          final grid = (rooms[i]['grid'] as List).cast<String>();
          expect(grid.length, LevelData.rows, reason: 'room $i must have ${LevelData.rows} rows');
          for (var r = 0; r < grid.length; r++) {
            expect(grid[r].length, LevelData.cols, reason: 'room $i row $r must be ${LevelData.cols} characters');
            for (final ch in grid[r].split('')) {
              expect(LevelData.allowed.contains(ch), isTrue, reason: 'room $i row $r has unknown character "$ch"');
            }
          }
        }
      });

      test('one start, one finish, and every marker stands on something', () {
        final rooms = (level['rooms'] as List).cast<Map>();
        // One tall grid, top first, plus an empty row under the bottom room.
        final grid = <String>[
          for (final r in rooms.reversed) ...(r['grid'] as List).cast<String>(),
          '.' * LevelData.cols,
        ];
        var starts = 0, finishes = 0;
        for (var g = 0; g < grid.length - 1; g++) {
          for (var c = 0; c < LevelData.cols; c++) {
            final ch = grid[g][c];
            if (ch == 'P') starts++;
            if (ch == 'E') finishes++;
            if ('PKEF'.contains(ch)) {
              expect(_solid.contains(grid[g + 1][c]) && grid[g + 1][c] != '^', isTrue,
                  reason: 'marker $ch at grid row $g col $c needs a platform directly below it');
            }
          }
        }
        expect(starts, 1, reason: 'exactly one P');
        expect(finishes, 1, reason: 'exactly one E');
      });

      test('parses', () {
        final data = LevelData.fromJson(level);
        expect(data.start.y, greaterThan(data.finish.y), reason: 'the finish must be above the start');
      });
    });
  }
}
