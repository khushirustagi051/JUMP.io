import 'dart:ui';

/// Colours for the smooth art, per biome.
class SmoothPalette {
  const SmoothPalette({
    required this.sky,
    required this.sunCore,
    required this.sunGlow,
    required this.sunX,
    required this.sunY,
    required this.sunR,
    required this.cloud,
    required this.far,
    required this.mid,
    required this.near,
    required this.rim,
    required this.fog,
    required this.fg,
    required this.top,
    required this.topLight,
    required this.body,
    required this.bodyDark,
    required this.accent,
    required this.glow,
    required this.lamp,
    required this.particle,
    required this.vignette,
  });

  /// Sky colours from top to bottom.
  final List<Color> sky;
  final Color sunCore, sunGlow;

  /// Sun position as a fraction of the view, and radius in world units
  /// (0 for no sun).
  final double sunX, sunY, sunR;
  final Color cloud;

  /// Silhouette layers, far to near.
  final Color far, mid, near;

  /// Light catching silhouette edges.
  final Color rim;
  final Color fog;

  /// Foreground silhouettes.
  final Color fg;

  /// Platform surface (grass/moss), its highlight, body and shadow.
  final Color top, topLight, body, bodyDark;

  /// Small details on platforms (stones, bricks, crystal tint).
  final Color accent;
  final Color glow, lamp, particle;
  final double vignette;

  static const meadow = SmoothPalette(
    sky: [Color(0xFF2A2152), Color(0xFF5E3A78), Color(0xFFC0627A), Color(0xFFF2985E), Color(0xFFFFD08A)],
    sunCore: Color(0xFFFFF3C8),
    sunGlow: Color(0xFFFFB46A),
    sunX: 0.7,
    sunY: 0.58,
    sunR: 22,
    cloud: Color(0xFFFFC4A8),
    far: Color(0xFFB4708E),
    mid: Color(0xFF6E466F),
    near: Color(0xFF34284A),
    rim: Color(0xFFFFA070),
    fog: Color(0xFFFFB892),
    fg: Color(0xFF140E1E),
    top: Color(0xFF6DB54C),
    topLight: Color(0xFFC4EE78),
    body: Color(0xFF7E5136),
    bodyDark: Color(0xFF3E2420),
    accent: Color(0xFFA9785A),
    glow: Color(0xFFFFE29A),
    lamp: Color(0xFFFFD07A),
    particle: Color(0xFFFFB45C),
    vignette: 0.28,
  );

  static const ruins = SmoothPalette(
    sky: [Color(0xFF111832), Color(0xFF283058), Color(0xFF4F5080), Color(0xFF8E6C8C), Color(0xFFD69479)],
    sunCore: Color(0xFFFFE0B8),
    sunGlow: Color(0xFFE08070),
    sunX: 0.24,
    sunY: 0.7,
    sunR: 14,
    cloud: Color(0xFF7E6A94),
    far: Color(0xFF5A5C88),
    mid: Color(0xFF2E2E4E),
    near: Color(0xFF1A1A30),
    rim: Color(0xFFC890A8),
    fog: Color(0xFF9AA0D0),
    fg: Color(0xFF0A0A16),
    top: Color(0xFF5E8D68),
    topLight: Color(0xFFA6CF8A),
    body: Color(0xFF6A6C88),
    bodyDark: Color(0xFF34344C),
    accent: Color(0xFF8E90AC),
    glow: Color(0xFFFFC878),
    lamp: Color(0xFFFFC070),
    particle: Color(0xFFFFB070),
    vignette: 0.42,
  );

  static const depths = SmoothPalette(
    sky: [Color(0xFF04030A), Color(0xFF0E0B24), Color(0xFF1E1748), Color(0xFF2A1F5E), Color(0xFF15103A)],
    sunCore: Color(0xFF000000),
    sunGlow: Color(0xFF000000),
    sunX: 0,
    sunY: 0,
    sunR: 0,
    cloud: Color(0xFF000000),
    far: Color(0xFF241C52),
    mid: Color(0xFF130F2E),
    near: Color(0xFF09071A),
    rim: Color(0xFF6E56D8),
    fog: Color(0xFF4B3CA8),
    fg: Color(0xFF020106),
    top: Color(0xFF7A5CF0),
    topLight: Color(0xFFC8B4FF),
    body: Color(0xFF282244),
    bodyDark: Color(0xFF110E22),
    accent: Color(0xFF3C3466),
    glow: Color(0xFF86E8FF),
    lamp: Color(0xFFB8A4FF),
    particle: Color(0xFFCFC4FF),
    vignette: 0.6,
  );

  static SmoothPalette forBiome(String biomeName) => switch (biomeName) {
        'Fallen Kingdom' => ruins,
        'Hollow Depths' => depths,
        _ => meadow,
      };
}
