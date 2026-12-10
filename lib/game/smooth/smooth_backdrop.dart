import 'dart:math' as math;
import 'dart:ui';

import '../side/px.dart' show Rng;
import 'palette.dart';

/// Smooth, layered backdrops: sky, sun glow, clouds, distant silhouettes,
/// fog and light rays. Drawn in view units (the canvas is already scaled).
abstract final class SmoothBackdrop {
  static final Paint _p = Paint()..isAntiAlias = true;

  /// Rolling outline made from a few sine waves (smooth, seeded).
  static double _wave(double x, double seed, double scale) =>
      math.sin(x / (37 * scale) + seed) * 0.5 +
      math.sin(x / (17 * scale) + seed * 2.3) * 0.3 +
      math.sin(x / (7.3 * scale) + seed * 4.1) * 0.12;

  static void draw(Canvas c, SmoothPalette pal, String biome, double w, double h, int seed) {
    final rng = Rng(seed * 31 + 7);
    _sky(c, pal, w, h);
    if (pal.sunR > 0) _sun(c, pal, w, h);
    switch (biome) {
      case 'Fallen Kingdom':
        _clouds(c, pal, w, h, rng, 4, 0.35);
        _rays(c, pal, w, h, rng, 0.05);
        _city(c, pal.far, w, h, h * 0.62, rng, lit: pal.glow, rim: pal.rim);
        _fog(c, pal.fog, h * 0.45, h * 0.85, 0.22);
        _ruins(c, pal.mid, w, h, rng, rim: pal.rim);
        _fog(c, pal.fog, h * 0.6, h, 0.18);
        _hills(c, pal.near, w, h, h * 0.86, 6, seed + 3.0, 0.7);
      case 'Hollow Depths':
        _cave(c, pal, w, h, rng);
      default:
        _clouds(c, pal, w, h, rng, 6, 0.55);
        _rays(c, pal, w, h, rng, 0.08);
        _hills(c, pal.far, w, h, h * 0.6, 18, seed.toDouble(), 1.6, rim: pal.rim);
        _fog(c, pal.fog, h * 0.5, h * 0.8, 0.25);
        _hills(c, pal.mid, w, h, h * 0.72, 12, seed + 1.7, 1.0, rim: pal.rim);
        _trees(c, pal.near, w, h, h * 0.8, rng, rim: pal.rim);
        _fog(c, pal.fog, h * 0.75, h, 0.16);
        _hills(c, pal.near, w, h, h * 0.9, 5, seed + 4.0, 0.6);
    }
  }

  static void _sky(Canvas c, SmoothPalette pal, double w, double h) {
    final stops = [for (var i = 0; i < pal.sky.length; i++) i / (pal.sky.length - 1)];
    _p.shader = Gradient.linear(Offset.zero, Offset(0, h), pal.sky, stops);
    c.drawRect(Rect.fromLTWH(0, 0, w, h), _p);
    _p.shader = null;
  }

  static void _sun(Canvas c, SmoothPalette pal, double w, double h) {
    final o = Offset(w * pal.sunX, h * pal.sunY);
    final r = pal.sunR;
    _p.shader = Gradient.radial(o, r * 6, [pal.sunGlow.withValues(alpha: 0.55), pal.sunGlow.withValues(alpha: 0)]);
    c.drawCircle(o, r * 6, _p);
    _p.shader = Gradient.radial(o, r * 2.2, [pal.sunCore.withValues(alpha: 0.7), pal.sunGlow.withValues(alpha: 0)]);
    c.drawCircle(o, r * 2.2, _p);
    _p.shader = null;
    c.drawCircle(o, r, _p..color = pal.sunCore);
  }

  static void _clouds(Canvas c, SmoothPalette pal, double w, double h, Rng rng, int n, double alpha) {
    final blur = Paint()
      ..isAntiAlias = true
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5);
    for (var i = 0; i < n; i++) {
      final cx = rng.range(0, w), cy = rng.range(h * 0.08, h * 0.45);
      final s = rng.range(10, 22);
      blur.color = pal.cloud.withValues(alpha: alpha * rng.range(0.6, 1));
      for (var k = 0; k < 5; k++) {
        c.drawOval(
          Rect.fromCenter(center: Offset(cx + (k - 2) * s * 0.55, cy + math.sin(k * 1.7) * s * 0.12), width: s * 1.4, height: s * 0.55),
          blur,
        );
      }
    }
  }

  static void _rays(Canvas c, SmoothPalette pal, double w, double h, Rng rng, double alpha) {
    final sx = w * (pal.sunR > 0 ? pal.sunX : 0.5), sy = -h * 0.1;
    for (var i = 0; i < 5; i++) {
      final x = rng.range(-w * 0.2, w * 1.1), spread = rng.range(10, 26);
      final path = Path()
        ..moveTo(sx, sy)
        ..lineTo(x - spread, h)
        ..lineTo(x + spread, h)
        ..close();
      _p.shader = Gradient.linear(Offset(sx, sy), Offset(x, h), [
        pal.glow.withValues(alpha: alpha * rng.range(0.6, 1.2)),
        pal.glow.withValues(alpha: 0),
      ]);
      c.drawPath(path, _p);
    }
    _p.shader = null;
  }

  static void _fog(Canvas c, Color col, double y0, double y1, double alpha) {
    _p.shader = Gradient.linear(Offset(0, y0), Offset(0, y1), [col.withValues(alpha: 0), col.withValues(alpha: alpha)]);
    c.drawRect(Rect.fromLTRB(-10, y0, 4000, y1), _p);
    _p.shader = null;
  }

  static void _hills(Canvas c, Color col, double w, double h, double base, double amp, double seed, double scale,
      {Color? rim}) {
    final path = Path()..moveTo(-10, h + 10);
    for (var x = -10.0; x <= w + 10; x += 3) {
      path.lineTo(x, base - amp * (_wave(x, seed, scale) + 0.5));
    }
    path
      ..lineTo(w + 10, h + 10)
      ..close();
    if (rim != null) {
      c.drawPath(
        path.shift(const Offset(0, -0.8)),
        Paint()
          ..color = rim.withValues(alpha: 0.35)
          ..isAntiAlias = true,
      );
    }
    c.drawPath(path, _p..color = col);
  }

  static void _trees(Canvas c, Color col, double w, double h, double base, Rng rng, {required Color rim}) {
    final trunk = Paint()
      ..color = col
      ..isAntiAlias = true
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final rimP = Paint()
      ..color = rim.withValues(alpha: 0.4)
      ..isAntiAlias = true;
    for (var x = rng.range(0, 30); x < w; x += rng.range(34, 70)) {
      final th = rng.range(28, 52), r = rng.range(9, 15);
      trunk.strokeWidth = rng.range(1.6, 2.6);
      c.drawLine(Offset(x, base + 6), Offset(x + rng.range(-2, 2), base - th), trunk);
      final top = Offset(x, base - th);
      for (var k = 0; k < 4; k++) {
        final o = top + Offset(rng.range(-r * 0.7, r * 0.7), rng.range(-r * 0.6, r * 0.3));
        final rr = r * rng.range(0.55, 0.85);
        c.drawCircle(o + const Offset(0.8, -0.8), rr, rimP);
        c.drawCircle(o, rr, _p..color = col);
      }
    }
  }

  static void _city(Canvas c, Color col, double w, double h, double base, Rng rng, {required Color lit, required Color rim}) {
    final window = Paint()..color = lit.withValues(alpha: 0.55);
    for (var x = rng.range(-10, 10); x < w + 20; x += rng.range(16, 34)) {
      final tw = rng.range(8, 18), th = rng.range(30, 80);
      final top = base - th;
      final path = Path()
        ..moveTo(x, h)
        ..lineTo(x, top);
      if (rng.chance(0.5)) {
        // Spire.
        path
          ..lineTo(x + tw / 2, top - rng.range(10, 24))
          ..lineTo(x + tw, top);
      } else {
        // Dome.
        path.arcToPoint(Offset(x + tw, top), radius: Radius.circular(tw / 2));
      }
      path
        ..lineTo(x + tw, h)
        ..close();
      c.drawPath(path, _p..color = col);
      c.drawLine(Offset(x + tw, top), Offset(x + tw, base), Paint()..color = rim.withValues(alpha: 0.25)..strokeWidth = 0.6);
      for (var k = 0; k < 3; k++) {
        if (rng.chance(0.4)) {
          c.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(x + rng.range(2, tw - 3), top + rng.range(6, th - 6), 1.4, 2.6),
              const Radius.circular(0.7),
            ),
            window,
          );
        }
      }
    }
  }

  static void _ruins(Canvas c, Color col, double w, double h, Rng rng, {required Color rim}) {
    final base = h * 0.82;
    // A great broken arch and scattered columns.
    final ax = rng.range(w * 0.45, w * 0.7), aw = rng.range(60, 90), ah = rng.range(60, 80);
    final arch = Path()
      ..moveTo(ax, h)
      ..lineTo(ax, base - ah * 0.55)
      ..arcToPoint(Offset(ax + aw, base - ah * 0.55), radius: Radius.circular(aw / 2))
      ..lineTo(ax + aw, h)
      ..lineTo(ax + aw - 10, h)
      ..lineTo(ax + aw - 10, base - ah * 0.5)
      ..arcToPoint(Offset(ax + 10, base - ah * 0.5), radius: Radius.circular(aw / 2 - 10), clockwise: false)
      ..lineTo(ax + 10, h)
      ..close();
    c.drawPath(arch, _p..color = col);
    for (var x = rng.range(0, 20); x < w; x += rng.range(40, 80)) {
      if ((x - ax).abs() < aw + 10) continue;
      final cw = rng.range(7, 11), chh = rng.range(40, 90);
      final top = base - chh;
      final p = Path()
        ..moveTo(x, h)
        ..lineTo(x, top + 3)
        ..lineTo(x + cw * 0.3, top)
        ..lineTo(x + cw * 0.6, top + 4)
        ..lineTo(x + cw, top + 1)
        ..lineTo(x + cw, h)
        ..close();
      c.drawPath(p, _p..color = col);
      c.drawRect(Rect.fromLTWH(x - 1.5, top + 6, cw + 3, 2.5), _p);
      c.drawLine(Offset(x + 0.6, top + 3), Offset(x + 0.6, base), Paint()..color = rim.withValues(alpha: 0.3)..strokeWidth = 0.6);
    }
  }

  static void _cave(Canvas c, SmoothPalette pal, double w, double h, Rng rng) {
    // Far wall glow.
    _p.shader = Gradient.radial(Offset(w * 0.5, h * 0.55), w * 0.6, [pal.fog.withValues(alpha: 0.35), pal.fog.withValues(alpha: 0)]);
    c.drawRect(Rect.fromLTWH(0, 0, w, h), _p);
    _p.shader = null;
    for (final (layer, col, depth) in [(0, pal.far, 0.55), (1, pal.mid, 0.75), (2, pal.near, 0.95)]) {
      // Stalactites from the top.
      for (var x = rng.range(-10, 0); x < w + 10; x += rng.range(10, 26) / depth) {
        final len = rng.range(16, 70) * depth, wd = rng.range(6, 14) * depth;
        final p = Path()
          ..moveTo(x - wd, -2)
          ..quadraticBezierTo(x - wd * 0.3, len * 0.6, x, len)
          ..quadraticBezierTo(x + wd * 0.3, len * 0.6, x + wd, -2)
          ..close();
        c.drawPath(p, _p..color = col);
      }
      // Stalagmites and rock from the bottom.
      final base = h * (0.78 + layer * 0.08);
      final ground = Path()..moveTo(-10, h + 5);
      for (var x = -10.0; x <= w + 10; x += 4) {
        ground.lineTo(x, base - 6 * (_wave(x, layer * 3.0 + 1, 0.8) + 0.5));
      }
      ground
        ..lineTo(w + 10, h + 5)
        ..close();
      c.drawPath(ground, _p..color = col);
      for (var x = rng.range(0, 30); x < w; x += rng.range(30, 70)) {
        final len = rng.range(14, 40) * depth, wd = rng.range(5, 10) * depth;
        final p = Path()
          ..moveTo(x - wd, base + 4)
          ..quadraticBezierTo(x - wd * 0.2, base - len * 0.5, x, base - len)
          ..quadraticBezierTo(x + wd * 0.2, base - len * 0.5, x + wd, base + 4)
          ..close();
        c.drawPath(p, _p..color = col);
      }
      if (layer == 0) _fog(c, pal.fog, h * 0.3, h * 0.9, 0.2);
      if (layer == 1) {
        // Glowing crystal clusters on the mid layer.
        for (var k = 0; k < 4; k++) {
          final cx = rng.range(10, w - 10), cy = base - rng.range(0, 6);
          _crystal(c, pal, cx, cy, rng.range(6, 12), rng);
        }
      }
    }
  }

  static void _crystal(Canvas c, SmoothPalette pal, double x, double y, double size, Rng rng) {
    _p.shader = Gradient.radial(Offset(x, y - size * 0.6), size * 2.2, [pal.glow.withValues(alpha: 0.35), pal.glow.withValues(alpha: 0)]);
    c.drawCircle(Offset(x, y - size * 0.6), size * 2.2, _p);
    _p.shader = null;
    for (var k = 0; k < 3; k++) {
      final dx = (k - 1) * size * 0.35, hgt = size * (k == 1 ? 1.4 : rng.range(0.7, 1.0)), wd = size * 0.22;
      final p = Path()
        ..moveTo(x + dx - wd, y)
        ..lineTo(x + dx - wd * 0.6, y - hgt * 0.8)
        ..lineTo(x + dx, y - hgt)
        ..lineTo(x + dx + wd * 0.6, y - hgt * 0.8)
        ..lineTo(x + dx + wd, y)
        ..close();
      _p.shader = Gradient.linear(Offset(x, y - hgt), Offset(x, y), [const Color(0xFFE8FBFF), pal.glow, const Color(0xFF3A5AA8)], [0, 0.4, 1]);
      c.drawPath(p, _p);
    }
    _p.shader = null;
  }

  /// Silhouetted grass and hanging vines at the screen corners, and a
  /// vignette.
  static void foreground(Canvas c, SmoothPalette pal, String biome, double w, double h, int seed) {
    final rng = Rng(seed * 43 + 19);
    final blade = Paint()
      ..color = pal.fg
      ..isAntiAlias = true;
    for (var side = 0; side < 2; side++) {
      for (var i = 0; i < 22; i++) {
        final x = side == 0 ? rng.range(-4, 40) : w - rng.range(-4, 40);
        final edge = side == 0 ? x : w - x;
        final len = rng.range(8, 30) * (1 - edge / 48).clamp(0.2, 1.0);
        final lean = rng.range(-6, 6);
        final p = Path()
          ..moveTo(x - 1.2, h + 1)
          ..quadraticBezierTo(x + lean * 0.4, h - len * 0.6, x + lean, h - len)
          ..quadraticBezierTo(x + lean * 0.4 + 0.6, h - len * 0.6, x + 1.2, h + 1)
          ..close();
        c.drawPath(p, blade);
      }
    }
    if (biome != 'Sunset Meadow') {
      final vine = Paint()
        ..color = pal.fg
        ..isAntiAlias = true
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 6; i++) {
        final x0 = i < 3 ? rng.range(0, 28) : w - rng.range(0, 28);
        final len = rng.range(24, 70);
        final p = Path()..moveTo(x0, -2);
        for (var y = 0.0; y < len; y += 4) {
          p.lineTo(x0 + math.sin(y * 0.15 + i) * 2.5, y);
        }
        vine.strokeWidth = rng.range(1.0, 2.2);
        c.drawPath(p, vine);
        c.drawCircle(Offset(x0 + math.sin(len * 0.15 + i) * 2.5, len), 2.2, blade);
      }
    }
    // Vignette.
    _p.shader = Gradient.radial(Offset(w / 2, h / 2), w * 0.7, [
      const Color(0x00000000),
      const Color(0x00000000),
      Color.fromRGBO(0, 0, 0, pal.vignette),
    ], [0, 0.55, 1]);
    c.drawRect(Rect.fromLTWH(0, 0, w, h), _p);
    _p.shader = null;
  }

  /// Drifting leaves, embers or fireflies (live, cheap).
  static void particles(Canvas c, SmoothPalette pal, String biome, double w, double h, double time, int seed) {
    final rng = Rng(seed * 41 + 17);
    final n = biome == 'Hollow Depths' ? 22 : 16;
    for (var i = 0; i < n; i++) {
      final bx = rng.range(0, w), by = rng.range(0, h), speed = rng.range(0.5, 1.5);
      switch (biome) {
        case 'Hollow Depths':
          final x = bx + math.sin(time * 0.7 * speed + i) * 8;
          final y = by + math.cos(time * 0.5 * speed + i * 2) * 6;
          final on = (math.sin(time * 2 + i * 1.7) + 1) / 2;
          _p.shader = Gradient.radial(Offset(x, y), 4, [pal.particle.withValues(alpha: 0.5 * on), pal.particle.withValues(alpha: 0)]);
          c.drawCircle(Offset(x, y), 4, _p);
          _p.shader = null;
          c.drawCircle(Offset(x, y), 0.6, _p..color = pal.particle.withValues(alpha: 0.5 + 0.5 * on));
        case 'Fallen Kingdom':
          final x = (bx + math.sin(time * 0.8 + i) * 6) % w;
          final y = (by - time * 10 * speed) % h;
          c.drawCircle(Offset(x, y), 0.7, _p..color = pal.particle.withValues(alpha: 0.8));
        default:
          final x = (bx + time * 9 * speed + math.sin(time + i) * 4) % w;
          final y = (by + time * 14 * speed) % h;
          c.save();
          c.translate(x, y);
          c.rotate(time * 2 * speed + i);
          c.drawOval(const Rect.fromLTWH(-1.4, -0.6, 2.8, 1.2), _p..color = pal.particle.withValues(alpha: 0.85));
          c.restore();
      }
    }
  }
}
