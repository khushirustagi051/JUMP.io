import '../../contracts/game_contract.dart';
import '../level/level_data.dart';
import '../patterns/pattern_engine.dart';
import '../tiles/tile.dart';

/// All tiles of a level, built lazily row by row and rebuilt on reset.
class Track {
  Track(this.level, {this.onBuild}) : engine = PatternEngine(level);

  final LevelData level;
  final PatternEngine engine;

  /// Called for each new tile so behaviours can set their initial state.
  final void Function(Tile tile)? onBuild;

  /// Safe rows drawn behind the start and after the finish.
  static const int leadIn = 6;
  static const int runOut = 14;

  final Map<int, List<Tile>> _rows = {};

  /// The 3 tiles of [r], left to right, or an empty list off the track.
  List<Tile> row(int r) {
    if (r < -leadIn || r >= level.finishRow + runOut) return const [];
    return _rows.putIfAbsent(r, () => _build(r));
  }

  List<Tile> _build(int r) {
    final tiles = <Tile>[];
    for (var lane = 0; lane < 3; lane++) {
      final Tile t;
      if (r < 0 || r >= level.finishRow) {
        t = Tile(row: r, lane: lane, code: TileCode.safe);
      } else {
        final res = engine.resolve(r, lane);
        t = Tile(row: r, lane: lane, code: res.code, patternId: res.patternId, slot: res.slot);
      }
      if (t.code == TileCode.gap) {
        t.solid = false;
        t.visible = false;
      } else if (t.code == TileCode.invisible) {
        t.visible = false;
      }
      onBuild?.call(t);
      tiles.add(t);
    }
    return tiles;
  }

  /// Forget every tile so the next access rebuilds them fresh.
  void reset() => _rows.clear();

  /// The solid tile under world position ([x], [z]), if any.
  Tile? floorAt(double x, double z, {double halfWidth = 0.1}) {
    final r = z.floor();
    final local = z - r;
    Tile? best;
    var bestDist = double.infinity;
    for (final t in row(r)) {
      if (!t.solid) continue;
      final d = (x - t.x).abs();
      if (d > 0.5 + halfWidth) continue;
      if (local < t.zStart - 0.02 || local > t.zEnd) continue;
      if (d < bestDist) {
        best = t;
        bestDist = d;
      }
    }
    return best;
  }
}
