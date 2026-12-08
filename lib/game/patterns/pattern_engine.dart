import '../../contracts/game_contract.dart';
import '../level/level_data.dart';

/// The tile chosen for one cell, and which pattern slot it came from.
class ResolvedTile {
  const ResolvedTile(this.code, {this.patternId, this.slot});

  final TileCode code;

  /// Null for hand-written rows and default tiles.
  final String? patternId;

  /// Index into the pattern as written in the file (not reversed).
  final int? slot;
}

/// Chooses tiles exactly as "How a tile is chosen" in docs/LEVEL_FORMAT.md.
class PatternEngine {
  PatternEngine(this.level);

  final LevelData level;

  ResolvedTile resolve(int row, int lane) {
    final override = level.rows[row];
    if (override != null) return ResolvedTile(override[lane]);
    for (var i = level.lanes.length - 1; i >= 0; i--) {
      final e = level.lanes[i];
      if (e.lane != lane || row < e.from || row >= e.to) continue;
      final seq = level.patterns[e.pattern]!;
      final k = (row - e.from + e.offset) % seq.length;
      final slot = e.reverse ? seq.length - 1 - k : k;
      return ResolvedTile(seq[slot], patternId: e.pattern, slot: slot);
    }
    return const ResolvedTile(TileCode.safe);
  }
}
