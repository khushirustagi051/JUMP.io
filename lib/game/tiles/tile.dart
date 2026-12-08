import '../../contracts/game_contract.dart';

/// Trap installed on a tile by The Delayed Troll.
enum TrapKind { spikes, drop }

/// One platform cell and its runtime state. Behaviours mutate this; the
/// renderer only reads it.
class Tile {
  Tile({
    required this.row,
    required this.lane,
    required this.code,
    this.patternId,
    this.slot,
  })  : homeX = lane - 1.0,
        x = lane - 1.0;

  final int row;

  /// 0 = left, 1 = centre, 2 = right.
  final int lane;
  final TileCode code;

  /// Pattern slot this tile came from, for the Pattern Journal.
  final String? patternId;
  final int? slot;

  /// Lane centre in world units (−1, 0, 1).
  final double homeX;

  /// Current centre; differs from [homeX] when a Betrayal slides.
  double x;

  /// Vertical offset of the top surface (negative while dropping).
  double y = 0;
  double vy = 0;

  /// Solid part of the tile along the row, 0–1 (Half Gone shrinks [zEnd]).
  double zStart = 0;
  double zEnd = 1;

  /// Whether the player can stand on it.
  bool solid = true;

  /// Whether it is drawn (Invisible Betrayal and gaps are not).
  bool visible = true;

  /// Behaviour-specific flags and timers.
  bool triggered = false;
  bool entered = false;
  double timer = 0;

  /// Visual-only: roll angle (Spin Cycle) and shake strength (0–1).
  double roll = 0;
  double shake = 0;

  TrapKind? trap;
  bool trapActive = false;

  /// 0–1 animation of the installed trap (spikes rising).
  double trapAnim = 0;

  /// Forces the death cause when the player falls where this tile was.
  DeathCause? fallCauseOverride;
}
