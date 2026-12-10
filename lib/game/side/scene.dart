import '../../contracts/game_contract.dart';
import 'biome.dart';

/// A platform in a room, in low-res pixels (y is the top surface).
class Plat {
  Plat(this.x, this.y, this.w, this.h, {this.trap, this.seed = 0});

  double x, y;
  final double w, h;

  /// Trap behaviour, or null for a plain platform. The game may change it,
  /// e.g. to make the floor under a Fake Finish crumble.
  TileCode? trap;
  final int seed;

  /// Fake Confidence / Half Gone: 0 = intact, 1 = fully fallen apart.
  double crumble = 0;

  /// Half Gone: true when the right half stays and the left half drops.
  bool keepRight = false;

  /// The Betrayal: how far it has slid (px) and in which direction.
  double slide = 0;

  /// The Spin Cycle: current angle in radians.
  double spin = 0;

  /// Invisible Betrayal: drawn as an outline once found.
  bool hidden = false;
  bool found = false;

  /// Delayed Troll spikes: 0 = down, 1 = fully up.
  double spikes = 0;
  bool bloody = false;
}

enum DecorKind { lantern, sign, flowers, mushroom, skull, banner, crystal, grave, bush }

class Decor {
  const Decor(this.kind, this.x, this.y, {this.seed = 0});
  final DecorKind kind;

  /// Bottom-centre position, in low-res pixels.
  final double x, y;
  final int seed;
}

enum HeroPose { idle, walk, charge, jump, apex, fall, fallLong, land, getUp, victory }

/// The player as the renderer sees it. (x, y) is the bottom centre.
class HeroView {
  HeroView(this.x, this.y, {this.pose = HeroPose.idle, this.facing = 1, this.charge = 0});
  double x, y;
  HeroPose pose;

  /// 1 = right, −1 = left.
  int facing;

  /// 0–1 jump charge, shown as a bar while charging.
  double charge;
}

/// A flying piece of the hero after a brutal death.
class Gib {
  const Gib(this.x, this.y, this.size, this.kind);
  final double x, y, size;

  /// 0 cloak, 1 scarf, 2 face, 3 blood.
  final int kind;
}

/// A blood mark left on the level.
class Splat {
  const Splat(this.x, this.y, this.w, {this.drip = 0});
  final double x, y, w;
  final double drip;
}

/// Everything needed to draw one room.
class SideScene {
  SideScene({
    required this.biome,
    required this.plats,
    this.decor = const [],
    this.hero,
    this.gibs = const [],
    this.splats = const [],
    this.time = 0,
    this.seed = 1,
    this.banner,
    this.gravityZones = const [],
    this.fakeFinish,
    this.flags = const [],
    this.camX = 0,
    this.camY = 0,
    this.walls = false,
    this.corpses = const [],
    this.roomLeft = 0,
    this.dust = const [],
    this.wallLeft = true,
    this.wallRight = true,
  });

  final Biome biome;
  final List<Plat> plats;
  final List<Decor> decor;
  final HeroView? hero;
  final List<Gib> gibs;
  final List<Splat> splats;
  final double time;

  /// Room seed: changes the backdrop layout.
  final int seed;

  /// In-world banner text, e.g. "LEVEL COMPLETE!".
  final String? banner;

  /// Columns (x, top, width, height) where gravity is reversed or lowered.
  final List<(double, double, double, double)> gravityZones;

  /// Bottom-centre of a finish flag, if this room has one.
  final (double, double)? fakeFinish;

  /// More finish flags (bottom-left of the pole).
  final List<(double, double)> flags;

  /// World y at the top of the screen. Everything except the backdrop,
  /// particles, banner and vignette scrolls by this.
  final double camY;

  /// World x at the left of the screen (negative when the screen is wider
  /// than the room).
  final double camX;

  /// Draw rock walls outside the room's left and right edges.
  final bool walls;

  /// Bodies left by earlier deaths: (x, bottom y, facing).
  final List<(double, double, int)> corpses;

  /// World x of the current room's left edge, and which sides are the edge
  /// of the map (walls) rather than a way into the next room.
  final double roomLeft;

  /// Dust puffs: (x, y, radius, opacity).
  final List<(double, double, double, double)> dust;
  final bool wallLeft, wallRight;
}
