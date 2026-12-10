import 'dart:math' as math;
import 'dart:ui';

import '../../contracts/game_contract.dart';
import '../side/px.dart' show Rng;
import '../side/scene.dart';
import 'palette.dart';

const _steel = Color(0xFFD8DCEA);
const _steelDark = Color(0xFF5A5E78);
const _blood = Color(0xFFA0142A);
const _bloodLight = Color(0xFFD8303E);
const _bone = Color(0xFFE6DECB);

/// Platforms, traps, decorations, flags and gore in the smooth style.
/// Coordinates are world units; the canvas is already scaled.
abstract final class SmoothProps {
  static final Paint _p = Paint()..isAntiAlias = true;
  static final Paint _s = Paint()
    ..isAntiAlias = true
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  // ------------------------------------------------------------ platforms

  static void platform(Canvas c, SmoothPalette pal, String biome, Plat p, double time) {
    if (p.hidden) return; // Invisible: no hint at all.
    if (p.trap == TileCode.spinCycle) {
      c.save();
      c.translate(p.x + p.w / 2, p.y + p.h / 2);
      c.rotate(p.spin);
      _plank(c, pal, -p.w / 2, -p.h / 2, p.w, math.min(p.h, 6));
      c.restore();
      return;
    }
    if (p.trap == TileCode.wall) {
      _stone(c, pal, p.x, p.y, p.w, p.h, Rng(p.seed * 7 + 3), block: true);
      return;
    }
    if (p.trap == TileCode.betrayal && p.slide != 0) _speed(c, pal, p);
    final crumbling = p.crumble > 0 && (p.trap == TileCode.fakeConfidence || p.trap == TileCode.halfGone);
    if (crumbling) {
      _crumbled(c, pal, biome, p, time);
    } else {
      body(c, pal, biome, p.x + p.slide, p.y, p.w, p.h, p.seed);
    }
    if (p.trap == TileCode.delayedTroll || p.spikes > 0) _spikes(c, p);
  }

  /// A plain platform body, by biome.
  static void body(Canvas c, SmoothPalette pal, String biome, double x, double y, double w, double h, int seed) {
    final rng = Rng(seed * 7 + w.toInt() * 13 + h.toInt());
    switch (biome) {
      case 'Fallen Kingdom':
        _stone(c, pal, x, y, w, h, rng);
      case 'Hollow Depths':
        _rock(c, pal, x, y, w, h, rng);
      default:
        _island(c, pal, x, y, w, h, rng);
    }
  }

  /// Floating grassy island: rounded earth that tapers underneath, a grass
  /// cap with tufts, a few hanging roots.
  static void _island(Canvas c, SmoothPalette pal, double x, double y, double w, double h, Rng rng) {
    final depth = h * 0.9 + 6 + w * 0.08;
    final under = Path()
      ..moveTo(x, y + 2)
      ..lineTo(x + w, y + 2)
      ..cubicTo(x + w + 1, y + h * 0.7, x + w * 0.75, y + depth * 0.9, x + w * 0.55, y + depth)
      ..cubicTo(x + w * 0.42, y + depth * 1.05, x + w * 0.2, y + depth * 0.7, x - 1, y + h * 0.6)
      ..close();
    _p.shader = Gradient.linear(Offset(0, y), Offset(0, y + depth), [pal.body, pal.bodyDark]);
    c.drawPath(under, _p);
    _p.shader = null;
    // Stones in the soil.
    for (var i = 0; i < (w / 9).ceil(); i++) {
      final sx = x + rng.range(3, w - 3), sy = y + rng.range(4, h * 0.9 + 2);
      c.drawOval(Rect.fromCenter(center: Offset(sx, sy), width: rng.range(1.5, 3), height: rng.range(1, 1.8)),
          _p..color = pal.accent.withValues(alpha: 0.7));
    }
    // Roots.
    _s
      ..color = pal.bodyDark
      ..strokeWidth = 0.7;
    for (var i = 0; i < (w / 16).ceil(); i++) {
      final rx = x + rng.range(w * 0.2, w * 0.8), len = rng.range(5, 13);
      final path = Path()
        ..moveTo(rx, y + depth * 0.6)
        ..quadraticBezierTo(rx + rng.range(-3, 3), y + depth * 0.6 + len * 0.6, rx + rng.range(-2, 2), y + depth * 0.6 + len);
      c.drawPath(path, _s);
    }
    // Grass cap.
    final cap = RRect.fromRectAndRadius(Rect.fromLTWH(x - 1.2, y - 0.6, w + 2.4, 4.4), const Radius.circular(2.2));
    _p.shader = Gradient.linear(Offset(0, y - 1), Offset(0, y + 4), [pal.topLight, pal.top]);
    c.drawRRect(cap, _p);
    _p.shader = null;
    // Drips of grass over the edge, and tufts on top.
    for (var gx = x; gx < x + w; gx += rng.range(2.5, 5)) {
      if (rng.chance(0.5)) {
        c.drawOval(Rect.fromLTWH(gx, y + 3, rng.range(1.2, 2.4), rng.range(1.5, 3.5)), _p..color = pal.top);
      }
      if (rng.chance(0.55)) {
        final len = rng.range(1.2, 3.2), lean = rng.range(-1, 1);
        final t = Path()
          ..moveTo(gx - 0.6, y)
          ..quadraticBezierTo(gx + lean * 0.5, y - len * 0.6, gx + lean, y - len)
          ..quadraticBezierTo(gx + lean * 0.5 + 0.3, y - len * 0.6, gx + 0.6, y)
          ..close();
        c.drawPath(t, _p..color = rng.chance(0.5) ? pal.topLight : pal.top);
      }
    }
  }

  /// Weathered stone with mossy top and hanging moss.
  static void _stone(Canvas c, SmoothPalette pal, double x, double y, double w, double h, Rng rng, {bool block = false}) {
    final rr = RRect.fromRectAndCorners(
      Rect.fromLTWH(x, y, w, h),
      topLeft: const Radius.circular(1.5),
      topRight: const Radius.circular(1.5),
      bottomLeft: Radius.circular(block ? 1.5 : 3),
      bottomRight: Radius.circular(block ? 1.5 : 3),
    );
    _p.shader = Gradient.linear(Offset(0, y), Offset(0, y + h), [pal.accent, pal.body, pal.bodyDark], [0, 0.35, 1]);
    c.drawRRect(rr, _p);
    _p.shader = null;
    // Brick seams.
    _s
      ..color = pal.bodyDark.withValues(alpha: 0.55)
      ..strokeWidth = 0.45;
    for (var row = 0; row * 4.5 < h - 1; row++) {
      final ry = y + 4.5 + row * 4.5;
      if (ry < y + h - 0.5) c.drawLine(Offset(x + 0.5, ry), Offset(x + w - 0.5, ry), _s);
      final off = (row.isOdd ? 4.5 : 0.0) + rng.range(0, 1.5);
      for (var bx = x + off + 7; bx < x + w - 1; bx += 9) {
        c.drawLine(Offset(bx, y + row * 4.5 + 0.6), Offset(bx, math.min(y + h - 0.6, ry)), _s);
      }
    }
    // Chips.
    for (var i = 0; i < w / 12; i++) {
      c.drawCircle(Offset(x + rng.range(1, w - 1), y + rng.range(1.5, h - 1)), rng.range(0.3, 0.7),
          _p..color = pal.bodyDark.withValues(alpha: 0.5));
    }
    // Moss: a wavy cap with strands.
    final moss = Path()..moveTo(x - 0.4, y + 1.2);
    for (var mx = x; mx <= x + w; mx += 1.5) {
      moss.lineTo(mx, y - 0.6 + math.sin(mx * 0.7 + rng.range(0, 1)) * 0.35);
    }
    moss
      ..lineTo(x + w + 0.4, y + 1.2)
      ..close();
    c.drawPath(moss, _p..color = pal.top);
    _s
      ..color = pal.top.withValues(alpha: 0.85)
      ..strokeWidth = 0.6;
    for (var i = 0; i < w / 10; i++) {
      final sx = x + rng.range(1, w - 1);
      c.drawLine(Offset(sx, y + 1), Offset(sx + rng.range(-0.5, 0.5), y + rng.range(2.5, 6)), _s);
    }
    c.drawLine(Offset(x + 0.5, y - 0.2), Offset(x + w - 0.5, y - 0.2), _s..color = pal.topLight.withValues(alpha: 0.6)..strokeWidth = 0.4);
  }

  /// Dark cave rock with a glowing moss rim and a crystal shard.
  static void _rock(Canvas c, SmoothPalette pal, double x, double y, double w, double h, Rng rng) {
    final depth = h * 0.9 + 6;
    final path = Path()..moveTo(x, y);
    for (var rx = x; rx <= x + w; rx += 3) {
      path.lineTo(rx, y - math.sin(rx * 0.4 + rng.range(0, 1)) * 0.5);
    }
    path
      ..lineTo(x + w, y + 1)
      ..cubicTo(x + w + 1, y + h, x + w * 0.7, y + depth, x + w * 0.5, y + depth + rng.range(0, 2))
      ..cubicTo(x + w * 0.3, y + depth, x - 1, y + h, x, y + 1)
      ..close();
    _p.shader = Gradient.linear(Offset(0, y), Offset(0, y + depth), [pal.accent, pal.body, pal.bodyDark], [0, 0.3, 1]);
    c.drawPath(path, _p);
    _p.shader = null;
    // Glowing rim.
    final glow = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = pal.top.withValues(alpha: 0.5)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2);
    c.drawLine(Offset(x + 0.5, y), Offset(x + w - 0.5, y), glow);
    c.drawLine(Offset(x + 0.5, y), Offset(x + w - 0.5, y), _s..color = pal.topLight..strokeWidth = 0.5);
    for (var i = 0; i < w / 6; i++) {
      final sx = x + rng.range(1, w - 1);
      c.drawLine(Offset(sx, y + 0.5), Offset(sx, y + rng.range(1.5, 5)), _s..color = pal.top.withValues(alpha: 0.7)..strokeWidth = 0.5);
    }
    if (w > 20) {
      final cx = rng.chance(0.5) ? x + 3 : x + w - 4;
      _p.shader = Gradient.radial(Offset(cx, y - 3), 8, [pal.glow.withValues(alpha: 0.35), pal.glow.withValues(alpha: 0)]);
      c.drawCircle(Offset(cx, y - 3), 8, _p);
      _p.shader = Gradient.linear(Offset(cx, y - 8), Offset(cx, y), [const Color(0xFFEFFCFF), pal.glow, const Color(0xFF3A5AA8)], [0, 0.4, 1]);
      c.drawPath(
        Path()
          ..moveTo(cx - 1.6, y)
          ..lineTo(cx - 0.8, y - 6)
          ..lineTo(cx, y - 8)
          ..lineTo(cx + 0.8, y - 6)
          ..lineTo(cx + 1.6, y)
          ..close(),
        _p,
      );
      _p.shader = null;
    }
  }

  static void _plank(Canvas c, SmoothPalette pal, double x, double y, double w, double h) {
    final rr = RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), const Radius.circular(1.5));
    _p.shader = Gradient.linear(Offset(0, y), Offset(0, y + h), [const Color(0xFFB47E52), const Color(0xFF6A4428)]);
    c.drawRRect(rr, _p);
    _p.shader = null;
    _s
      ..color = const Color(0xFF4A2E1C).withValues(alpha: 0.6)
      ..strokeWidth = 0.4;
    for (var gx = x + 7; gx < x + w - 2; gx += 8) {
      c.drawLine(Offset(gx, y + 0.4), Offset(gx, y + h - 0.4), _s);
    }
    c.drawCircle(Offset(x + w / 2, y + h / 2), 1.4, _p..color = _steelDark);
    c.drawCircle(Offset(x + w / 2, y + h / 2), 0.6, _p..color = _steel);
  }

  static void _speed(Canvas c, SmoothPalette pal, Plat p) {
    final dir = p.slide.sign;
    for (var i = 0; i < 4; i++) {
      final ly = p.y + 1.5 + i * (p.h / 4);
      final len = 12 + i * 4.0;
      final start = dir > 0 ? p.x + p.slide - len - 2 : p.x + p.slide + p.w + 2;
      _p.shader = Gradient.linear(Offset(start, ly), Offset(start + len, ly), [
        pal.topLight.withValues(alpha: dir > 0 ? 0 : 0.5),
        pal.topLight.withValues(alpha: dir > 0 ? 0.5 : 0),
      ]);
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(start, ly, len, 0.8), const Radius.circular(0.4)), _p);
    }
    _p.shader = null;
  }

  static void _crumbled(Canvas c, SmoothPalette pal, String biome, Plat p, double time) {
    final half = p.trap == TileCode.halfGone;
    final pieces = half ? 3 : 5;
    final solidW = half ? p.w / 2 : 0.0;
    final fallX = half && p.keepRight ? p.x : p.x + solidW;
    final keepX = half && p.keepRight ? p.x + p.w / 2 : p.x - 3;
    if (half) {
      c.save();
      c.clipRect(Rect.fromLTWH(keepX, p.y - 10, solidW + 3, p.h + 40));
      body(c, pal, biome, p.x, p.y, p.w, p.h, p.seed);
      c.restore();
    }
    final pw = (p.w - solidW) / pieces;
    final rng = Rng(p.seed + 99);
    for (var i = 0; i < pieces; i++) {
      final px = fallX + i * pw;
      final drop = p.crumble * p.crumble * (20 + rng.range(0, 40));
      final rot = p.crumble * rng.range(-0.6, 0.6);
      c.save();
      c.translate(px + pw / 2, p.y + drop);
      c.rotate(rot);
      c.translate(-(px + pw / 2), -p.y);
      c.clipRect(Rect.fromLTWH(px, p.y - 10, pw, p.h + 40));
      body(c, pal, biome, p.x, p.y, p.w, p.h, p.seed);
      c.restore();
    }
    // Dust.
    for (var i = 0; i < 10; i++) {
      final dx = fallX + rng.range(0, p.w - solidW);
      final dy = p.y + p.h + p.crumble * rng.range(2, 30);
      c.drawCircle(Offset(dx, dy), rng.range(0.6, 1.6) * (1 - p.crumble * 0.5),
          _p..color = pal.accent.withValues(alpha: 0.6 * (1 - p.crumble)));
    }
  }

  static void _spikes(Canvas c, Plat p) {
    final h = 6.5 * p.spikes;
    if (h < 0.5) return;
    for (var sx = p.x + 0.8; sx + 4 <= p.x + p.w; sx += 4.6) {
      final path = Path()
        ..moveTo(sx, p.y + 0.5)
        ..lineTo(sx + 2, p.y - h)
        ..lineTo(sx + 4, p.y + 0.5)
        ..close();
      _p.shader = Gradient.linear(Offset(sx, 0), Offset(sx + 4, 0), [_steel, _steelDark]);
      c.drawPath(path, _p);
      _p.shader = null;
      if (p.bloody) {
        c.drawPath(
          Path()
            ..moveTo(sx + 1.1, p.y - h * 0.45)
            ..lineTo(sx + 2, p.y - h)
            ..lineTo(sx + 2.9, p.y - h * 0.45)
            ..close(),
          _p..color = _blood,
        );
        c.drawCircle(Offset(sx + 2.2, p.y - h * 0.3), 0.5, _p..color = _bloodLight);
      }
    }
  }

  // ----------------------------------------------------------- effects

  static void gravityZone(Canvas c, SmoothPalette pal, (double, double, double, double) z, double time) {
    final (x, y, w, h) = z;
    _p.shader = Gradient.linear(Offset(x, 0), Offset(x + w, 0), [
      pal.glow.withValues(alpha: 0),
      pal.glow.withValues(alpha: 0.12),
      pal.glow.withValues(alpha: 0),
    ], [0, 0.5, 1]);
    c.drawRect(Rect.fromLTWH(x, y, w, h), _p);
    _p.shader = null;
    final rng = Rng(x.toInt() * 3 + 1);
    for (var i = 0; i < 14; i++) {
      final px = x + rng.range(1, w - 1);
      final py = y + h - ((rng.range(0, h) + time * 22) % h);
      c.drawCircle(Offset(px, py), 0.6, _p..color = pal.glow.withValues(alpha: 0.8));
    }
  }

  static void flag(Canvas c, SmoothPalette pal, double x, double y, double time) {
    _p.shader = Gradient.radial(Offset(x + 6, y - 22), 18, [pal.glow.withValues(alpha: 0.3), pal.glow.withValues(alpha: 0)]);
    c.drawCircle(Offset(x + 6, y - 22), 18, _p);
    _p.shader = null;
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y - 30, 1.4, 30), const Radius.circular(0.7)), _p..color = _bone);
    c.drawCircle(Offset(x + 0.7, y - 31), 1.3, _p..color = const Color(0xFFFFD27A));
    final cloth = Path()..moveTo(x + 1.4, y - 29);
    for (var i = 0; i <= 14; i++) {
      cloth.lineTo(x + 1.4 + i, y - 29 + math.sin(time * 5 - i * 0.5) * 1.2 * (i / 14));
    }
    for (var i = 14; i >= 0; i--) {
      cloth.lineTo(x + 1.4 + i, y - 20 + math.sin(time * 5 - i * 0.5) * 1.2 * (i / 14));
    }
    cloth.close();
    _p.shader = Gradient.linear(Offset(x, y - 29), Offset(x + 15, y - 20), [const Color(0xFFF4F0EA), const Color(0xFFC8C0D8)]);
    c.drawPath(cloth, _p);
    _p.shader = null;
  }

  // ---------------------------------------------------------- decorations

  static void decor(Canvas c, SmoothPalette pal, Decor d) {
    final rng = Rng(d.seed * 5 + d.x.toInt());
    final x = d.x, y = d.y;
    switch (d.kind) {
      case DecorKind.lantern:
        _p.shader = Gradient.radial(Offset(x, y - 24), 20, [pal.lamp.withValues(alpha: 0.35), pal.lamp.withValues(alpha: 0)]);
        c.drawCircle(Offset(x, y - 24), 20, _p);
        _p.shader = null;
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x - 0.7, y - 22, 1.4, 22), const Radius.circular(0.7)), _p..color = pal.fg);
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x - 2.6, y - 28, 5.2, 6.4), const Radius.circular(1.4)), _p..color = pal.fg);
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x - 1.7, y - 27, 3.4, 4.4), const Radius.circular(1)), _p..color = pal.lamp);
        c.drawCircle(Offset(x - 0.4, y - 25.6), 0.7, _p..color = const Color(0xFFFFFFFF));
      case DecorKind.sign:
        _s
          ..color = const Color(0xFF5A3A22)
          ..strokeWidth = 1.2;
        c.drawLine(Offset(x, y), Offset(x, y - 15), _s);
        c.drawPath(
          Path()
            ..moveTo(x - 7, y - 18)
            ..lineTo(x + 5, y - 18)
            ..lineTo(x + 8.5, y - 15)
            ..lineTo(x + 5, y - 12)
            ..lineTo(x - 7, y - 12)
            ..close(),
          _p..color = const Color(0xFF9A6A42),
        );
      case DecorKind.flowers:
        for (var i = 0; i < 5; i++) {
          final fx = x + rng.range(-6, 6), fh = rng.range(2, 4.5);
          c.drawLine(Offset(fx, y), Offset(fx, y - fh), _s..color = pal.top..strokeWidth = 0.4);
          final petal = [const Color(0xFFFF8AA8), const Color(0xFFFFE08A), const Color(0xFFFFFFFF), const Color(0xFFC0A0FF)][rng.irange(0, 3)];
          c.drawCircle(Offset(fx, y - fh), 0.9, _p..color = petal);
        }
      case DecorKind.mushroom:
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x - 0.8, y - 3, 1.6, 3), const Radius.circular(0.6)), _p..color = const Color(0xFFF0E6D6));
        c.drawPath(
          Path()
            ..moveTo(x - 3.2, y - 3)
            ..quadraticBezierTo(x, y - 7.5, x + 3.2, y - 3)
            ..close(),
          _p..color = const Color(0xFFD84848),
        );
        c.drawCircle(Offset(x - 1, y - 4.5), 0.5, _p..color = const Color(0xFFFFFFFF));
      case DecorKind.skull:
        c.drawOval(Rect.fromLTWH(x - 2.8, y - 5, 5.6, 4.4), _p..color = _bone);
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x - 1.8, y - 1.6, 3.6, 1.6), const Radius.circular(0.5)), _p);
        c.drawCircle(Offset(x - 1.1, y - 3), 0.7, _p..color = pal.fg);
        c.drawCircle(Offset(x + 1.1, y - 3), 0.7, _p);
      case DecorKind.banner:
        final cloth = Path()
          ..moveTo(x - 5, y + 1)
          ..lineTo(x + 5, y + 1)
          ..lineTo(x + 5, y + 19)
          ..lineTo(x, y + 15)
          ..lineTo(x - 5, y + 19)
          ..close();
        _p.shader = Gradient.linear(Offset(x - 5, 0), Offset(x + 5, 0), [const Color(0xFFB83A44), const Color(0xFF6E1A28)]);
        c.drawPath(cloth, _p);
        _p.shader = null;
        c.drawLine(Offset(x - 6, y), Offset(x + 6, y), _s..color = pal.fg..strokeWidth = 0.9);
        c.drawCircle(Offset(x, y + 7), 1.4, _p..color = pal.glow);
      case DecorKind.crystal:
        _p.shader = Gradient.radial(Offset(x, y - 6), 10, [pal.glow.withValues(alpha: 0.4), pal.glow.withValues(alpha: 0)]);
        c.drawCircle(Offset(x, y - 6), 10, _p);
        _p.shader = Gradient.linear(Offset(x, y - 11), Offset(x, y), [const Color(0xFFEFFCFF), pal.glow, const Color(0xFF3A5AA8)], [0, 0.4, 1]);
        c.drawPath(
          Path()
            ..moveTo(x - 2.5, y)
            ..lineTo(x - 1.2, y - 9)
            ..lineTo(x, y - 11)
            ..lineTo(x + 1.2, y - 9)
            ..lineTo(x + 2.5, y)
            ..close(),
          _p,
        );
        c.drawPath(
          Path()
            ..moveTo(x + 2, y)
            ..lineTo(x + 4.2, y - 5.5)
            ..lineTo(x + 5.4, y)
            ..close(),
          _p,
        );
        _p.shader = null;
      case DecorKind.grave:
        c.drawRRect(
          RRect.fromRectAndCorners(Rect.fromLTWH(x - 3.5, y - 9, 7, 9), topLeft: const Radius.circular(3.5), topRight: const Radius.circular(3.5)),
          _p..color = pal.accent,
        );
        c.drawLine(Offset(x, y - 7), Offset(x, y - 3.5), _s..color = pal.bodyDark..strokeWidth = 0.6);
        c.drawLine(Offset(x - 1.4, y - 5.8), Offset(x + 1.4, y - 5.8), _s);
      case DecorKind.bush:
        for (final (dx, dy, r) in [(-3.0, -2.6, 3.0), (2.0, -3.4, 3.8), (0.0, -1.6, 2.6)]) {
          c.drawCircle(Offset(x + dx, y + dy), r, _p..color = pal.top);
        }
        c.drawCircle(Offset(x + 1.2, y - 5.6), 1.2, _p..color = pal.topLight.withValues(alpha: 0.7));
    }
  }

  // --------------------------------------------------------------- gore

  static void splat(Canvas c, Splat s) {
    c.drawOval(Rect.fromLTWH(s.x, s.y - 0.9, s.w, 1.8), _p..color = _blood);
    c.drawOval(Rect.fromLTWH(s.x + s.w * 0.2, s.y - 0.8, s.w * 0.5, 0.8), _p..color = _bloodLight.withValues(alpha: 0.6));
    if (s.drip > 0) {
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(s.x + s.w / 2 - 0.4, s.y, 0.8, s.drip), const Radius.circular(0.4)), _p..color = _blood);
      c.drawCircle(Offset(s.x + s.w / 2, s.y + s.drip), 0.7, _p);
    }
  }

  static void gib(Canvas c, Gib g) {
    final col = switch (g.kind) {
      0 => const Color(0xFF262236),
      1 => const Color(0xFFD9333F),
      2 => const Color(0xFFEDE7DF),
      _ => _blood,
    };
    if (g.kind == 3) {
      c.drawCircle(Offset(g.x, g.y), g.size * 0.55, _p..color = col);
    } else {
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(g.x, g.y, g.size, g.size * 0.8), Radius.circular(g.size * 0.35)), _p..color = col);
    }
  }
}
