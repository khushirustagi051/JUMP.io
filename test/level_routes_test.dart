// Proves every level can be finished, using the real physics: from each
// standable platform it tries every start position, direction and charge,
// and follows where the jumps land.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jump/contracts/game_contract.dart';
import 'package:jump/game/level/level_data.dart';
import 'package:jump/game/world/world.dart';

/// Platforms you can stand on and jump from without a trap getting you.
bool _standable(Body b) =>
    b.code == TileCode.safe ||
    b.code == TileCode.wall ||
    b.code == TileCode.invisible ||
    b.code == TileCode.delayedTroll ||
    b.code == TileCode.halfGone ||
    b.code == TileCode.spinCycle ||
    b.code == TileCode.pattern;

/// Row label for messages, e.g. "room 1 row 7 cols 8-10".
String describe(LevelData level, Body b) {
  final room = b.def.room;
  final rm = level.rooms[room];
  final row = ((b.top - rm.top) / LevelData.cell).round();
  final c0 = ((b.def.x - rm.left) / LevelData.cell).round();
  final c1 = c0 + (b.def.w / LevelData.cell).round() - 1;
  return 'room $room row $row cols $c0-$c1 (${b.code.code})';
}

/// Returns the platforms reached from the start, and whether the finish was.
(Set<Body>, bool) solve(LevelData level) {
  final w = GameWorld(level);
  final fakeFloors = <Body>{
    for (final f in w.fakeFlags)
      ...w.bodies.where(
        (b) => (b.top - f.marker.y).abs() < 1 && f.marker.x >= b.left && f.marker.x <= b.left + b.def.w,
      ),
  };
  Body under(Marker m) =>
      w.bodies.firstWhere((b) => (b.top - m.y).abs() < 1 && m.x >= b.left && m.x <= b.left + b.def.w);
  final start = under(level.start);
  final goal = under(level.finish);

  final seen = <Body>{start};
  final queue = [start];
  var finished = false;
  while (queue.isNotEmpty && !finished) {
    final from = queue.removeLast();
    // Walking off either edge (some ledges must be walked off, not jumped from).
    for (final dir in const [-1, 1]) {
      w.reset();
      w.hero
        ..x = dir < 0 ? from.left + 2 : from.left + from.def.w - 2
        ..y = from.top
        ..apexY = from.top
        ..grounded = true
        ..on = from;
      w
        ..left = dir < 0
        ..right = dir > 0;
      var airborne = false;
      for (var i = 0; i < 400; i++) {
        w.step(1 / 120);
        if (w.finished) {
          finished = true;
          break;
        }
        if (w.dead) break;
        if (!w.hero.grounded) {
          airborne = true;
        } else if (airborne) {
          final on = w.hero.on!;
          if (identical(on, goal)) finished = true;
          if (_standable(on) && !fakeFloors.contains(on) && seen.add(on)) queue.add(on);
          break;
        }
        if (i > 60 && !airborne) break;
      }
    }
    // ignore: avoid_print
    if (const bool.fromEnvironment('DEBUG_SOLVER')) print('expand ${describe(level, from)}');
    // Half Gone: after one half drops you can still stand on the other.
    final halves = from.code == TileCode.halfGone ? const [false, true] : const [null];
    for (final keepRight in halves) {
      for (var x = from.left + 1; x <= from.left + from.def.w - 1; x += 6) {
        if (keepRight != null) {
          final mid = from.left + from.def.w / 2;
          if (keepRight ? x < mid + 2 : x > mid - 2) continue;
        }
        for (final dir in const [-1, 0, 1]) {
          for (var charge = 0.0; charge <= 1.0001; charge += 0.05) {
            // A spin plank flips 0.4 s after you land: only jumps you can charge by then.
            if (from.code == TileCode.spinCycle && charge > 0.55) continue;
            w.reset();
            if (keepRight != null) {
              from
                ..state = 2
                ..view.keepRight = keepRight;
            }
            w.hero
              ..x = x
              ..y = from.top
              ..apexY = from.top
              ..grounded = true
              ..on = from
              ..charging = true
              ..charge = charge;
            w
              ..left = dir < 0
              ..right = dir > 0;
            for (var i = 0; i < 400; i++) {
              w.step(1 / 120);
              if (i == 1) {
                w
                  ..left = false
                  ..right = false;
              }
              if (w.finished) {
                finished = true;
                break;
              }
              if (w.dead) break;
              if (i > 2 && w.hero.grounded) {
                final on = w.hero.on!;
                if (identical(on, goal)) finished = true;
                if (_standable(on) && !fakeFloors.contains(on) && seen.add(on)) queue.add(on);
                break;
              }
            }
            if (finished) break;
          }
          if (finished) break;
        }
        if (finished) break;
      }
    }
  }
  return (seen, finished);
}

void main() {
  final files = Directory('assets/levels').listSync().whereType<File>().where((f) => f.path.endsWith('.json')).toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  for (final f in files) {
    test('${f.uri.pathSegments.last} can be finished', () {
      final level = LevelData.fromJson(jsonDecode(f.readAsStringSync()) as Map<String, dynamic>);
      final (seen, finished) = solve(level);
      expect(
        finished,
        isTrue,
        reason: 'finish not reachable. Reached:\n${seen.map((b) => describe(level, b)).join('\n')}',
      );
    });
  }
}
