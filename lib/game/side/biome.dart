import 'dart:ui';

enum FarStyle { mountains, city, cave }

enum MidStyle { trees, ruins, crystals }

enum Ground { grass, stone, rock }

enum Drift { leaves, embers, fireflies }

/// The look of one stretch of the game. The game moves from a warm sunset
/// meadow, through a ruined kingdom at dusk, into dark purple depths.
class Biome {
  const Biome({
    required this.name,
    required this.sky,
    required this.hasSun,
    this.sunX = 0.7,
    this.sunY = 0.5,
    this.sunR = 18,
    this.sunColor = const Color(0xFFFFF1B8),
    this.sunGlow = const Color(0xFFFFC27A),
    required this.clouds,
    required this.cloudLight,
    required this.cloudShade,
    required this.farStyle,
    required this.farBack,
    required this.far,
    required this.farRim,
    required this.midStyle,
    required this.mid,
    required this.midRim,
    required this.haze,
    required this.hazeAlpha,
    required this.fg,
    required this.ground,
    required this.top,
    required this.topLight,
    required this.body,
    required this.bodyLight,
    required this.bodyDark,
    required this.outline,
    required this.glow,
    required this.lamp,
    required this.drift,
    required this.particle,
    required this.vignette,
  });

  final String name;

  /// Sky colours from top to bottom.
  final List<Color> sky;
  final bool hasSun;
  final double sunX, sunY, sunR;
  final Color sunColor, sunGlow;
  final int clouds;
  final Color cloudLight, cloudShade;
  final FarStyle farStyle;
  final Color farBack, far, farRim;
  final MidStyle midStyle;
  final Color mid, midRim;
  final Color haze;
  final double hazeAlpha;

  /// Near-black foreground silhouettes.
  final Color fg;
  final Ground ground;

  /// Platform colours: surface (grass or moss), body, outline.
  final Color top, topLight, body, bodyLight, bodyDark, outline;

  /// Glowing details (crystals, magic) and lamp light.
  final Color glow, lamp;
  final Drift drift;
  final Color particle;

  /// 0–1 darkening at the screen edges.
  final double vignette;

  static const meadow = Biome(
    name: 'Fallen Kingdom',
    sky: [Color(0xFF3B2F6B), Color(0xFF8A4A86), Color(0xFFE0707A), Color(0xFFFFA55C), Color(0xFFFFD27A)],
    hasSun: true,
    sunX: 0.68,
    sunY: 0.47,
    sunR: 20,
    clouds: 6,
    cloudLight: Color(0xFFFFC6B0),
    cloudShade: Color(0xFFC9708A),
    farStyle: FarStyle.mountains,
    farBack: Color(0xFFC07A96),
    far: Color(0xFF8A527E),
    farRim: Color(0xFFF0A08A),
    midStyle: MidStyle.trees,
    mid: Color(0xFF2E3550),
    midRim: Color(0xFFF08A60),
    haze: Color(0xFFFFB38A),
    hazeAlpha: 0.22,
    fg: Color(0xFF1A1424),
    ground: Ground.grass,
    top: Color(0xFF6FBF4A),
    topLight: Color(0xFFC0EC6E),
    body: Color(0xFF7A4E36),
    bodyLight: Color(0xFFA06C48),
    bodyDark: Color(0xFF4A2C22),
    outline: Color(0xFF22161E),
    glow: Color(0xFFFFE08A),
    lamp: Color(0xFFFFD27A),
    drift: Drift.leaves,
    particle: Color(0xFFFFB35C),
    vignette: 0.12,
  );

  static const ruins = Biome(
    name: 'Blue Ruins',
    sky: [Color(0xFF1E1B3E), Color(0xFF3D2F6A), Color(0xFF6E4A8A), Color(0xFFB8647A), Color(0xFFE8946A)],
    hasSun: true,
    sunX: 0.26,
    sunY: 0.6,
    sunR: 13,
    sunColor: Color(0xFFFFD6A6),
    sunGlow: Color(0xFFD8706A),
    clouds: 4,
    cloudLight: Color(0xFFA0709E),
    cloudShade: Color(0xFF5A3E72),
    farStyle: FarStyle.city,
    farBack: Color(0xFF6E5088),
    far: Color(0xFF463A6E),
    farRim: Color(0xFFC08098),
    midStyle: MidStyle.ruins,
    mid: Color(0xFF241E3C),
    midRim: Color(0xFF9A6488),
    haze: Color(0xFF9A72B0),
    hazeAlpha: 0.26,
    fg: Color(0xFF0E0B18),
    ground: Ground.stone,
    top: Color(0xFF5E8A5A),
    topLight: Color(0xFF94C06E),
    body: Color(0xFF6E6680),
    bodyLight: Color(0xFF9A90AC),
    bodyDark: Color(0xFF443E58),
    outline: Color(0xFF14111E),
    glow: Color(0xFFFFC870),
    lamp: Color(0xFFFFC870),
    drift: Drift.embers,
    particle: Color(0xFFFFB06A),
    vignette: 0.28,
  );

  static const depths = Biome(
    name: 'Hollow Depths',
    sky: [Color(0xFF07060F), Color(0xFF130F2A), Color(0xFF261B52), Color(0xFF362670), Color(0xFF1E1644)],
    hasSun: false,
    clouds: 0,
    cloudLight: Color(0xFF000000),
    cloudShade: Color(0xFF000000),
    farStyle: FarStyle.cave,
    farBack: Color(0xFF2E2258),
    far: Color(0xFF1B1538),
    farRim: Color(0xFF5E4AA8),
    midStyle: MidStyle.crystals,
    mid: Color(0xFF110D22),
    midRim: Color(0xFF7A5AE0),
    haze: Color(0xFF5A46B0),
    hazeAlpha: 0.26,
    fg: Color(0xFF040308),
    ground: Ground.rock,
    top: Color(0xFF6E52E6),
    topLight: Color(0xFFC0A8FF),
    body: Color(0xFF2A2446),
    bodyLight: Color(0xFF423A66),
    bodyDark: Color(0xFF18142C),
    outline: Color(0xFF07060C),
    glow: Color(0xFF8AE6FF),
    lamp: Color(0xFFC0A8FF),
    drift: Drift.fireflies,
    particle: Color(0xFFD0C4FF),
    vignette: 0.5,
  );

  /// The same look under another name (the final levels' art replaces the
  /// procedural look; their names show in the HUD).
  Biome renamed(String n) => Biome(
    name: n,
    sky: sky,
    hasSun: hasSun,
    sunX: sunX,
    sunY: sunY,
    sunR: sunR,
    sunColor: sunColor,
    sunGlow: sunGlow,
    clouds: clouds,
    cloudLight: cloudLight,
    cloudShade: cloudShade,
    farStyle: farStyle,
    farBack: farBack,
    far: far,
    farRim: farRim,
    midStyle: midStyle,
    mid: mid,
    midRim: midRim,
    haze: haze,
    hazeAlpha: hazeAlpha,
    fg: fg,
    ground: ground,
    top: top,
    topLight: topLight,
    body: body,
    bodyLight: bodyLight,
    bodyDark: bodyDark,
    outline: outline,
    glow: glow,
    lamp: lamp,
    drift: drift,
    particle: particle,
    vignette: vignette,
  );

  static final clock = ruins.renamed('Clockwork Cathedral');
  static final gold = meadow.renamed('Golden Sanctum');
  static final rot = depths.renamed('Corrupted Sanctum');

  /// Level 0–1 meadow, 2–3 ruins, 4+ depths.
  static Biome forLevel(int index) => index <= 1 ? meadow : (index <= 3 ? ruins : depths);
}
