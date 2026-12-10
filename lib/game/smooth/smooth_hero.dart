import 'dart:math' as math;
import 'dart:ui';

import '../side/scene.dart';

/// The wanderer, drawn smooth: a small hooded figure with a pale mask and a
/// long red scarf. (x, y) of the HeroView is the bottom centre; the figure is
/// about 11 wide and 18 tall in world units.
abstract final class SmoothHero {
  static final Paint _p = Paint()..isAntiAlias = true;

  static const _cloakTop = Color(0xFF3C3658);
  static const _cloakBottom = Color(0xFF17142A);
  static const _mask = Color(0xFFEEE8E0);
  static const _maskShade = Color(0xFFC9C0C8);
  static const _eye = Color(0xFF0B0910);
  static const _scarf = Color(0xFFE0363F);
  static const _scarfDark = Color(0xFF8A1C2A);
  static const _rim = Color(0xFFFFC9A0);

  static void draw(Canvas c, HeroView h, double time) {
    var sx = 1.0, sy = 1.0, bob = 0.0, lift = 0.4;
    switch (h.pose) {
      case HeroPose.idle:
        bob = math.sin(time * 2.4) * 0.25;
      case HeroPose.charge:
        sy = 1 - 0.2 * h.charge;
        sx = 1 + 0.12 * h.charge;
        bob = math.sin(time * 30) * 0.15 * h.charge;
      case HeroPose.jump:
        sy = 1.1;
        sx = 0.92;
        lift = 1.2;
      case HeroPose.fall:
        sy = 1.04;
        sx = 0.97;
        lift = -1.0;
    }
    c.save();
    c.translate(h.x, h.y);
    c.scale(sx * h.facing, sy);
    c.translate(0, bob);

    _scarfTail(c, time, lift);

    // Legs.
    final tucked = h.pose == HeroPose.jump || h.pose == HeroPose.fall;
    _p.color = _cloakBottom;
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(-2.4, tucked ? -2.6 : -2.2, 1.7, tucked ? 1.8 : 2.2), const Radius.circular(0.8)), _p);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0.7, tucked ? -2.2 : -2.2, 1.7, tucked ? 1.6 : 2.2), const Radius.circular(0.8)), _p);

    // Cloak.
    final body = Path()
      ..moveTo(-3.0, -10.5)
      ..cubicTo(-4.4, -7.2, -5.4, -3.8, -5.0, -1.6)
      ..quadraticBezierTo(-3.4, -0.8, -1.8, -1.9)
      ..quadraticBezierTo(0, -0.8, 1.8, -1.9)
      ..quadraticBezierTo(3.4, -0.8, 5.0, -1.6)
      ..cubicTo(5.4, -3.8, 4.4, -7.2, 3.0, -10.5)
      ..close();
    _p.shader = Gradient.linear(const Offset(0, -10.5), const Offset(0, -1), [_cloakTop, _cloakBottom]);
    c.drawPath(body, _p);
    _p.shader = null;
    // Rim light on the front edge.
    c.drawPath(
      Path()
        ..moveTo(3.0, -10.2)
        ..cubicTo(4.2, -7.2, 5.1, -4.0, 4.8, -2.0),
      Paint()
        ..isAntiAlias = true
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.45
        ..color = _rim.withValues(alpha: 0.35),
    );

    // Scarf wrap at the neck.
    _p.shader = Gradient.linear(const Offset(-3, -11), const Offset(3, -9), [_scarfDark, _scarf]);
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-3.4, -11.4, 6.8, 2.4), const Radius.circular(1.2)), _p);
    _p.shader = null;

    // Hood with a soft point.
    final hood = Path()
      ..moveTo(-4.6, -11.2)
      ..cubicTo(-5.2, -15.2, -2.6, -18.2, 0.2, -18.6)
      ..quadraticBezierTo(-0.6, -17.6, 0.6, -17.6)
      ..cubicTo(3.6, -17.4, 5.4, -15, 4.8, -11.2)
      ..close();
    _p.shader = Gradient.linear(const Offset(0, -18.6), const Offset(0, -11), [_cloakTop, _cloakBottom]);
    c.drawPath(hood, _p);
    _p.shader = null;

    // Mask and eyes.
    final mask = Rect.fromCenter(center: const Offset(0.9, -13.4), width: 6.2, height: 5.6);
    _p.shader = Gradient.linear(mask.topLeft, mask.bottomRight, [_mask, _maskShade]);
    c.drawOval(mask, _p);
    _p.shader = null;
    final blink = (time % 4.2) < 0.12 ? 0.25 : 1.0;
    _p.color = _eye;
    c.drawOval(Rect.fromCenter(center: const Offset(-0.4, -13.5), width: 1.25, height: 2.4 * blink), _p);
    c.drawOval(Rect.fromCenter(center: const Offset(2.2, -13.5), width: 1.25, height: 2.4 * blink), _p);
    c.restore();

    if (h.pose == HeroPose.charge && h.charge > 0) _chargeBar(c, h);
  }

  static void _scarfTail(Canvas c, double time, double lift) {
    // A tapering ribbon trailing behind (negative x is behind after the flip).
    const n = 11;
    final top = <Offset>[], bottom = <Offset>[];
    for (var i = 0; i <= n; i++) {
      final t = i / n;
      final wave = math.sin(time * 8 - i * 0.75) * (0.3 + i * 0.16);
      final x = -2.6 - i * 1.35;
      final y = -10.2 + wave + lift * i * 0.32;
      final half = 1.0 * (1 - t) + 0.3;
      top.add(Offset(x, y - half));
      bottom.add(Offset(x, y + half));
    }
    final path = Path()..moveTo(top.first.dx, top.first.dy);
    for (final o in top.skip(1)) {
      path.lineTo(o.dx, o.dy);
    }
    for (final o in bottom.reversed) {
      path.lineTo(o.dx, o.dy);
    }
    path.close();
    _p.shader = Gradient.linear(const Offset(-2.6, 0), Offset(-2.6 - n * 1.35, 0), [_scarf, _scarfDark]);
    c.drawPath(path, _p);
    _p.shader = null;
  }

  static void _chargeBar(Canvas c, HeroView h) {
    final r = Rect.fromLTWH(h.x - 8, h.y - 24, 16, 2.4);
    c.drawRRect(RRect.fromRectAndRadius(r.inflate(0.6), const Radius.circular(1.8)), _p..color = const Color(0xCC0B0910));
    final fill = Rect.fromLTWH(r.left, r.top, r.width * h.charge, r.height);
    final col = Color.lerp(const Color(0xFFFFE08A), const Color(0xFFFF4A3A), h.charge)!;
    _p.shader = Gradient.linear(fill.topLeft, fill.bottomLeft, [Color.lerp(col, const Color(0xFFFFFFFF), 0.4)!, col]);
    c.drawRRect(RRect.fromRectAndRadius(fill, const Radius.circular(1.2)), _p);
    _p.shader = null;
    c.drawRRect(
      RRect.fromRectAndRadius(fill.inflate(1.2), const Radius.circular(2)),
      Paint()
        ..isAntiAlias = true
        ..color = col.withValues(alpha: 0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5),
    );
  }
}
