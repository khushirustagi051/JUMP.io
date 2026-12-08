// Checks every assets/levels/*.json against docs/LEVEL_FORMAT.md.
// Run with: flutter test test/levels_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jump/contracts/game_contract.dart';

final _codes = TileCode.values.map((t) => t.code).toSet();

/// Resolves the tile code at [row], [lane] exactly as LEVEL_FORMAT.md says.
String resolve(Map<String, dynamic> level, int row, int lane) {
  final rows = (level['rows'] as Map?) ?? const {};
  final override = rows['$row'] as String?;
  if (override != null) return override.split(' ')[lane];
  final lanes = (level['lanes'] as List?) ?? const [];
  for (final entry in lanes.reversed) {
    final e = entry as Map;
    if (e['lane'] != lane) continue;
    final from = e['from'] as int, to = e['to'] as int;
    if (row < from || row >= to) continue;
    var seq = List<String>.from(level['patterns'][e['pattern']] as List);
    if (e['reverse'] == true) seq = seq.reversed.toList();
    final k = row - from + ((e['offset'] as int?) ?? 0);
    return seq[k % seq.length];
  }
  return 'S';
}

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
        expect(level['speed'], isA<num>());
        expect((level['speed'] as num) >= 4 && (level['speed'] as num) <= 14, isTrue, reason: 'speed 4–14');
        expect(level['gravity'], isA<num>());
        expect(level['finishRow'], isA<int>());
        expect(level['finishRow'] as int, greaterThanOrEqualTo(60));
        for (final k in ['minTimeMs', 'parTimeMs', 'deathTarget']) {
          expect(level[k], isA<int>(), reason: k);
        }
        expect(level['minTimeMs'] as int, lessThan(level['parTimeMs'] as int));
      });

      test('palette has 4–8 #RRGGBB colours', () {
        final p = level['palette'] as List;
        expect(p.length, inInclusiveRange(4, 8));
        for (final c in p) {
          expect(RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(c as String), isTrue, reason: c);
        }
      });

      test('patterns use only known tile codes', () {
        final patterns = level['patterns'] as Map;
        expect(patterns, isNotEmpty);
        patterns.forEach((id, seq) {
          expect(seq, isA<List>());
          expect(seq, isNotEmpty, reason: 'pattern $id is empty');
          for (final c in seq as List) {
            expect(_codes.contains(c), isTrue, reason: 'pattern $id has unknown code $c');
          }
        });
      });

      test('lane entries are valid', () {
        final patterns = level['patterns'] as Map;
        for (final e in (level['lanes'] as List).cast<Map>()) {
          expect(e['lane'], isIn([0, 1, 2]));
          expect(e['from'] as int, lessThan(e['to'] as int));
          expect(patterns.containsKey(e['pattern']), isTrue, reason: 'unknown pattern ${e['pattern']}');
        }
      });

      test('row overrides are 3 known codes inside the level', () {
        final finish = level['finishRow'] as int;
        ((level['rows'] as Map?) ?? {}).forEach((key, value) {
          final r = int.tryParse(key as String);
          expect(r, isNotNull, reason: 'row key "$key" is not a number');
          expect(r! >= 0 && r < finish, isTrue, reason: 'row $r is outside 0..finishRow-1');
          final parts = (value as String).split(' ');
          expect(parts.length, 3, reason: 'row $r must be 3 codes separated by single spaces');
          for (final c in parts) {
            expect(_codes.contains(c), isTrue, reason: 'row $r has unknown code $c');
          }
        });
      });

      test('checkpoints are ascending, inside the level and all safe', () {
        final finish = level['finishRow'] as int;
        final cps = (level['checkpoints'] as List).cast<int>();
        for (var i = 0; i < cps.length; i++) {
          expect(cps[i] > 0 && cps[i] < finish, isTrue, reason: 'checkpoint ${cps[i]}');
          if (i > 0) expect(cps[i], greaterThan(cps[i - 1]));
          for (var lane = 0; lane < 3; lane++) {
            expect(resolve(level, cps[i], lane), 'S', reason: 'checkpoint row ${cps[i]} lane $lane must be S');
          }
        }
      });

      test('params only use known codes', () {
        ((level['params'] as Map?) ?? {}).forEach((code, _) {
          expect(_codes.contains(code), isTrue, reason: 'params has unknown code $code');
        });
      });

      test('the first 5 rows are all safe', () {
        for (var r = 0; r < 5; r++) {
          for (var lane = 0; lane < 3; lane++) {
            expect(resolve(level, r, lane), 'S', reason: 'row $r lane $lane');
          }
        }
      });

      test('no stretch of 3+ rows is a gap in every lane (unjumpable)', () {
        final finish = level['finishRow'] as int;
        var run = 0;
        for (var r = 0; r < finish; r++) {
          final allGap = List.generate(3, (l) => resolve(level, r, l)).every((c) => c == 'X');
          run = allGap ? run + 1 : 0;
          expect(run, lessThan(3), reason: 'rows ${r - 2}..$r are gaps in every lane');
        }
      });
    });
  }
}
