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
  const RoomDef(this.biome, this.grid, this.rx, this.ry);

  /// "kingdom", "blue" or "depths" (old names "meadow" and "ruins" still work).
  final String biome;

  /// [LevelData.rows] strings of [LevelData.cols] characters, top row first.
  final List<String> grid;

  /// Position on the level map, in screens: x to the right, y upwards.
  final int rx, ry;

  double get left => rx * LevelData.width;
  double get top => -ry * LevelData.roomHeight;
  double get right => left + LevelData.width;
  double get bottom => top + LevelData.roomHeight;

  bool contains(double x, double y) => x >= left && x < right && y >= top && y < bottom;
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

  /// The screens of the level, the starting one first.
  final List<RoomDef> rooms;
  final Map<String, Map<String, num>> params;

  final List<PlatDef> plats;
  final List<Marker> markers;
  final List<Zone> zones;

  /// Rules for pattern platforms, by digit (docs/LEVEL_FORMAT.md).
  final Map<String, List<Map<String, dynamic>>> patterns;

  /// The room containing a world point, or -1 if it's outside every room.
  int roomIndexAt(double x, double y) {
    for (var i = 0; i < rooms.length; i++) {
      if (rooms[i].contains(x, y)) return i;
    }
    return -1;
  }

  /// Whether the map has a room at screen position ([rx], [ry]).
  bool hasRoom(int rx, int ry) => rooms.any((r) => r.rx == rx && r.ry == ry);

  /// The lowest point of the map, and its left and right edges.
  double get mapBottom => rooms.map((r) => r.bottom).reduce((a, b) => a > b ? a : b);
  double get mapLeft => rooms.map((r) => r.left).reduce((a, b) => a < b ? a : b);
  double get mapRight => rooms.map((r) => r.right).reduce((a, b) => a > b ? a : b);

  Marker get start => markers.firstWhere((m) => m.kind == MarkerKind.start);
  Marker get finish => markers.firstWhere((m) => m.kind == MarkerKind.finish);

  /// Checkpoints, in the order they appear in the file.
  List<Marker> get checkpoints => markers.where((m) => m.kind == MarkerKind.checkpoint).toList();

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
    final defaultBiome = (j['biome'] as String?) ?? 'kingdom';
    // Each room may say where it is on the map ("at": [x, y], y upwards).
    // Without it, rooms stack upwards in order, as in older level files.
    final rooms = [
      for (final (i, r) in roomList.indexed)
        RoomDef(
          (r['biome'] as String?) ?? defaultBiome,
          (r['grid'] as List).cast<String>().map((s) => s.padRight(cols, '.').substring(0, cols)).toList(),
          ((r['at'] as List?)?[0] as num?)?.toInt() ?? 0,
          ((r['at'] as List?)?[1] as num?)?.toInt() ?? i,
        ),
    ];
    final params = <String, Map<String, num>>{};
    ((j['params'] as Map?) ?? const {}).forEach((k, v) {
      params[k as String] = (v as Map).map((a, b) => MapEntry(a as String, b as num));
    });
    bool has(int rx, int ry) => rooms.any((r) => r.rx == rx && r.ry == ry);

    final plats = <PlatDef>[];
    final markers = <Marker>[];
    final zones = <Zone>[];
    for (var ri = 0; ri < rooms.length; ri++) {
      final room = rooms[ri];
      final grid = room.grid;
      final ox = room.left, oy = room.top;
      final groundBelow = has(room.rx, room.ry - 1);

      // Horizontal runs of the same platform character.
      final runs = <(int row, int c0, int c1, String ch)>[];
      for (var g = 0; g < rows && g < grid.length; g++) {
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
        } else if (g == rows - 1 && !groundBelow) {
          h = 30; // the bottom of the map is solid ground
        }
        final y = oy + g * cell;
        if (_digits.contains(ch)) {
          // One body per cell, so each cell can drop or grow spikes alone.
          for (var c = c0; c <= c1; c++) {
            plats.add(PlatDef(ox + c * cell, y, cell, h, TileCode.pattern, ri, group: ch, cell: c - c0));
          }
          continue;
        }
        plats.add(PlatDef(ox + c0 * cell, y, (c1 - c0 + 1) * cell, h, TileCode.fromCode(ch)!, ri));
      }

      // Markers stand on the bottom of their cell.
      for (var g = 0; g < rows && g < grid.length; g++) {
        for (var c = 0; c < cols; c++) {
          final kind = _markerCodes[grid[g][c]];
          if (kind != null) markers.add(Marker(kind, ox + c * cell + cell / 2, oy + (g + 1) * cell, ri));
        }
      }

      // Gravity zones: horizontal runs of G, merged downwards.
      final zoneRuns = <(int, int, int)>[];
      for (var g = 0; g < rows && g < grid.length; g++) {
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
        zones.add(Zone(ox + c0 * cell, oy + g * cell, (c1 - c0 + 1) * cell, (bottom - g + 1) * cell));
      }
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
