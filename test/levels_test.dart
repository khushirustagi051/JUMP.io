// Checks every assets/levels/*.json against docs/LEVEL_FORMAT.md.
// Run with: flutter test test/levels_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jump/game/level/level_data.dart';

const _biomes = {'kingdom', 'blue', 'depths', 'clock', 'gold', 'rot', 'meadow', 'ruins'};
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
        final data = LevelData.fromJson(level);
        String? cellAt(int roomIndex, int row, int col) {
          final r = data.rooms[roomIndex];
          if (row < LevelData.rows) return r.grid[row][col];
          // The row below the bottom of a room is the top of the room under it.
          for (final o in data.rooms) {
            if (o.rx == r.rx && o.ry == r.ry - 1) return o.grid[0][col];
          }
          return null;
        }

        var starts = 0, finishes = 0;
        for (var i = 0; i < data.rooms.length; i++) {
          for (var g = 0; g < LevelData.rows; g++) {
            for (var c = 0; c < LevelData.cols; c++) {
              final ch = data.rooms[i].grid[g][c];
              if (ch == 'P') starts++;
              if (ch == 'E') finishes++;
              if ('PKEF'.contains(ch)) {
                final below = cellAt(i, g + 1, c);
                expect(
                  below != null && _solid.contains(below) && below != '^',
                  isTrue,
                  reason: 'marker $ch in room $i row $g col $c needs a platform directly below it',
                );
              }
            }
          }
        }
        expect(starts, 1, reason: 'exactly one P');
        expect(finishes, 1, reason: 'exactly one E');
      });

      test('rooms do not overlap and are all connected', () {
        final data = LevelData.fromJson(level);
        final at = {for (final r in data.rooms) (r.rx, r.ry)};
        expect(at.length, data.rooms.length, reason: 'two rooms share a position');
        final seen = {at.first};
        final todo = [at.first];
        while (todo.isNotEmpty) {
          final (x, y) = todo.removeLast();
          for (final n in [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]) {
            if (at.contains(n) && seen.add(n)) todo.add(n);
          }
        }
        expect(seen.length, at.length, reason: 'every room must touch another');
      });
      test('parses', () {
        LevelData.fromJson(level);
      });
    });
  }
}
