import 'dart:ui';

/// Colour roles derived from a level's palette (background first, track
/// second, then accents).
class LevelColors {
  LevelColors._({
    required this.bg,
    required this.voidColor,
    required this.skyGlow,
    required this.star,
    required this.tileA,
    required this.tileB,
    required this.front,
    required this.side,
    required this.edge,
    required this.tell,
    required this.danger,
    required this.warm,
    required this.accent,
    required this.good,
  });

  factory LevelColors.of(List<Color> p) {
    final n = p.length;
    final bg = p[0];
    final track = p[1];
    final accent = p[n > 4 ? 4 : n - 1];
    return LevelColors._(
      bg: bg,
      voidColor: darken(bg, 0.45),
      skyGlow: Color.lerp(bg, track, 0.55)!,
      star: Color.lerp(bg, const Color(0xFFFFFFFF), 0.55)!,
      tileA: track,
      tileB: Color.lerp(track, accent, 0.16)!,
      front: darken(track, 0.5),
      side: darken(track, 0.32),
      edge: Color.lerp(track, accent, 0.5)!,
      tell: darken(track, 0.45),
      danger: p[2],
      warm: p[3 < n ? 3 : n - 1],
      accent: accent,
      good: p[n - 1],
    );
  }

  final Color bg;
  final Color voidColor;
  final Color skyGlow;
  final Color star;
  final Color tileA;
  final Color tileB;
  final Color front;
  final Color side;
  final Color edge;
  final Color tell;
  final Color danger;
  final Color warm;
  final Color accent;
  final Color good;

  static const Color white = Color(0xFFF4F4F4);
  static const Color ink = Color(0xFF14141E);

  static Color darken(Color c, double f) => Color.lerp(c, const Color(0xFF000000), f)!;
}
