import '../../contracts/game_contract.dart';

/// Kinds of marker cell in a level grid.
enum MarkerKind { start, checkpoint, finish, fakeFinish }

/// A platform as written in the level file, in world pixels.
/// World y grows downwards; room 0 (the bottom room) spans y 0..300.
class PlatDef {
  const PlatDef(this.x, this.y, this.w, this.h, this.code, this.room, {this.group, this.cell = 0});
  final double x, y, w, h;
  final TileCode code;
  final int room;

  /// Pattern platforms: the digit naming the group, and this cell's index
  /// in it (0 = leftmost).
  final String? group;
  final int cell;
}

/// A start, checkpoint or finish. (x, y) is the bottom centre of the cell,
/// which is where the player stands.
class Marker {
  const Marker(this.kind, this.x, this.y, this.room);
  final MarkerKind kind;
  final double x, y;
  final int room;
}

/// A rectangle of low gravity.
class Zone {
  const Zone(this.x, this.y, this.w, this.h);
  final double x, y, w, h;
  bool contains(double px, double py) => px >= x && px < x + w && py >= y && py < y + h;
}

/// One screen of the level.
class RoomDef {
  const RoomDef(this.biome, this.grid);

  /// "meadow", "ruins" or "depths".
  final String biome;

  /// [LevelData.rows] strings of [LevelData.cols] characters, top row first.
  final List<String> grid;
}

/// A parsed level file (docs/LEVEL_FORMAT.md).
class LevelData {
  LevelData._({
    required this.id,
    required this.name,
    required this.minTimeMs,
    required this.parTimeMs,
    required this.deathTarget,
    required this.rooms,
    required this.params,
    required this.plats,
    required this.markers,
    required this.zones,
    required this.patterns,
  });

  static const int cols = 24;
  static const int rows = 12;
  static const double cell = 15;
  static const double width = cols * cell;
  static const double roomHeight = rows * cell;

  /// Thickness of a normal platform (the rest of its cell is air).
  static const double platThickness = 10;

  final String id;
  final String name;
  final int minTimeMs;
  final int parTimeMs;
  final int deathTarget;

  /// Bottom room first.
  final List<RoomDef> rooms;
  final Map<String, Map<String, num>> params;

  final List<PlatDef> plats;
  final List<Marker> markers;
  final List<Zone> zones;

  /// Rules for pattern platforms, by digit (docs/LEVEL_FORMAT.md).
  final Map<String, List<Map<String, dynamic>>> patterns;

  /// Top edge (world y) of room [i]. Room 0 is the bottom room.
  static double roomTop(int i) => -i * roomHeight;

  /// The room containing world y.
  int roomAt(double y) {
    final i = (-y / roomHeight).ceil();
    return i.clamp(0, rooms.length - 1);
  }

  Marker get start => markers.firstWhere((m) => m.kind == MarkerKind.start);
  Marker get finish => markers.firstWhere((m) => m.kind == MarkerKind.finish);

  /// Checkpoints, lowest first.
  List<Marker> get checkpoints => markers.where((m) => m.kind == MarkerKind.checkpoint).toList()
    ..sort((a, b) => b.y.compareTo(a.y));

  num param(String code, String key, num fallback) => params[code]?[key] ?? fallback;

  static const _digits = {'1', '2', '3', '4', '5', '6', '7', '8', '9'};
  static const _platCodes = {'=', '#', 'B', 'H', 'C', 'R', 'I', 'D', '^', ..._digits};
  static const _markerCodes = {
    'P': MarkerKind.start,
    'K': MarkerKind.checkpoint,
    'E': MarkerKind.finish,
    'F': MarkerKind.fakeFinish,
  };

  /// Every character allowed in a grid.
  static const allowed = {'.', 'G', ..._platCodes, 'P', 'K', 'E', 'F'};

  factory LevelData.fromJson(Map<String, dynamic> j) {
    final roomList = (j['rooms'] as List).cast<Map<String, dynamic>>();
    final defaultBiome = (j['biome'] as String?) ?? 'meadow';
    final rooms = [
      for (final r in roomList)
        RoomDef((r['biome'] as String?) ?? defaultBiome, (r['grid'] as List).cast<String>()),
    ];
    final params = <String, Map<String, num>>{};
    ((j['params'] as Map?) ?? const {}).forEach((k, v) {
      params[k as String] = (v as Map).map((a, b) => MapEntry(a as String, b as num));
    });

    // One tall grid, top row of the top room first.
    final total = rooms.length * rows;
    final top = roomTop(rooms.length - 1);
    final grid = <String>[];
    for (var i = rooms.length - 1; i >= 0; i--) {
      grid.addAll(rooms[i].grid.map((s) => s.padRight(cols, '.').substring(0, cols)));
    }
    int roomOfRow(int g) => rooms.length - 1 - g ~/ rows;
    double yOfRow(int g) => top + g * cell;

    // Horizontal runs of the same platform character.
    final runs = <(int row, int c0, int c1, String ch)>[];
    for (var g = 0; g < total; g++) {
      final line = grid[g];
      var c = 0;
      while (c < cols) {
        final ch = line[c];
        if (!_platCodes.contains(ch)) {
          c++;
          continue;
        }
        var e = c;
        while (e + 1 < cols && line[e + 1] == ch) {
          e++;
        }
        runs.add((g, c, e, ch));
        c = e + 1;
      }
    }

    // Walls stack: merge identical '#' runs in consecutive rows.
    final plats = <PlatDef>[];
    final used = List<bool>.filled(runs.length, false);
    for (var i = 0; i < runs.length; i++) {
      if (used[i]) continue;
      final (g, c0, c1, ch) = runs[i];
      var h = platThickness;
      if (ch == '#') {
        var bottom = g;
        for (var k = i + 1; k < runs.length; k++) {
          final (g2, a, b, ch2) = runs[k];
          if (g2 > bottom + 1) break;
          if (!used[k] && g2 == bottom + 1 && a == c0 && b == c1 && ch2 == '#') {
            used[k] = true;
            bottom = g2;
          }
        }
        h = (bottom - g + 1) * cell;
      } else if (g == total - 1) {
        h = 30; // the very bottom row is solid ground
      }
      if (_digits.contains(ch)) {
        // One body per cell, so each cell can drop or grow spikes alone.
        for (var c = c0; c <= c1; c++) {
          plats.add(PlatDef(c * cell, yOfRow(g), cell, h, TileCode.pattern, roomOfRow(g), group: ch, cell: c - c0));
        }
        continue;
      }
      plats.add(PlatDef(c0 * cell, yOfRow(g), (c1 - c0 + 1) * cell, h, TileCode.fromCode(ch)!, roomOfRow(g)));
    }

    // Markers stand on the bottom of their cell.
    final markers = <Marker>[];
    for (var g = 0; g < total; g++) {
      for (var c = 0; c < cols; c++) {
        final kind = _markerCodes[grid[g][c]];
        if (kind != null) markers.add(Marker(kind, c * cell + cell / 2, yOfRow(g) + cell, roomOfRow(g)));
      }
    }

    // Gravity zones: horizontal runs of G, merged downwards.
    final zones = <Zone>[];
    final zoneRuns = <(int, int, int)>[];
    for (var g = 0; g < total; g++) {
      var c = 0;
      while (c < cols) {
        if (grid[g][c] != 'G') {
          c++;
          continue;
        }
        var e = c;
        while (e + 1 < cols && grid[g][e + 1] == 'G') {
          e++;
        }
        zoneRuns.add((g, c, e));
        c = e + 1;
      }
    }
    final zUsed = List<bool>.filled(zoneRuns.length, false);
    for (var i = 0; i < zoneRuns.length; i++) {
      if (zUsed[i]) continue;
      final (g, c0, c1) = zoneRuns[i];
      var bottom = g;
      for (var k = i + 1; k < zoneRuns.length; k++) {
        final (g2, a, b) = zoneRuns[k];
        if (!zUsed[k] && g2 == bottom + 1 && a == c0 && b == c1) {
          zUsed[k] = true;
          bottom = g2;
        }
      }
      zones.add(Zone(c0 * cell, yOfRow(g), (c1 - c0 + 1) * cell, (bottom - g + 1) * cell));
    }

    return LevelData._(
      id: j['id'] as String,
      name: j['name'] as String,
      minTimeMs: j['minTimeMs'] as int,
      parTimeMs: j['parTimeMs'] as int,
      deathTarget: j['deathTarget'] as int,
      rooms: rooms,
      params: params,
      plats: plats,
      markers: markers,
      zones: zones,
      patterns: ((j['patterns'] as Map?) ?? const {}).map(
        (k, v) => MapEntry(k as String, (v as List).cast<Map<String, dynamic>>()),
      ),
    );
  }
}
