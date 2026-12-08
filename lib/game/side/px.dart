import 'dart:math' as math;
import 'dart:ui';

/// Pixel-art drawing helpers for the low-resolution canvas. Every shape is
/// drawn with anti-aliasing off and snapped to whole pixels.
class Px {
  Px(this.c);

  final Canvas c;
  final Paint _p = Paint()..isAntiAlias = false;
  final Path _path = Path();

  void rect(double x, double y, double w, double h, Color col) {
    if (w <= 0 || h <= 0) return;
    c.drawRect(
      Rect.fromLTWH(x.floorToDouble(), y.floorToDouble(), w.roundToDouble(), h.roundToDouble()),
      _p..color = col,
    );
  }

  void dot(double x, double y, Color col) => rect(x, y, 1, 1, col);

  /// Filled circle built from horizontal spans.
  void disc(double cx, double cy, double r, Color col) {
    final ri = r.floor();
    for (var dy = -ri; dy <= ri; dy++) {
      final half = math.sqrt(math.max(0, r * r - dy * dy)).floor();
      rect(cx - half, cy + dy, half * 2 + 1, 1, col);
    }
  }

  /// Circle filled with a 50% checker pattern (soft glow edges).
  void ditherDisc(double cx, double cy, double r, Color col) {
    final ri = r.floor();
    for (var dy = -ri; dy <= ri; dy++) {
      final half = math.sqrt(math.max(0, r * r - dy * dy)).floor();
      final y = (cy + dy).floor();
      for (var x = (cx - half).floor(); x <= (cx + half).floor(); x++) {
        if (((x + y) & 1) == 0) dot(x.toDouble(), y.toDouble(), col);
      }
    }
  }

  /// A 50% checker over a rectangle.
  void checker(double x, double y, double w, double h, Color col, {int phase = 0}) {
    final x0 = x.floor(), y0 = y.floor();
    for (var yy = 0; yy < h; yy++) {
      for (var xx = ((yy + phase + x0 + y0) & 1); xx < w; xx += 2) {
        dot((x0 + xx).toDouble(), (y0 + yy).toDouble(), col);
      }
    }
  }

  /// A sparse 25% pattern (every other pixel on every other row).
  void sparse(double x, double y, double w, double h, Color col, {int phase = 0}) {
    final x0 = x.floor(), y0 = y.floor();
    for (var yy = (phase & 1); yy < h; yy += 2) {
      for (var xx = ((yy >> 1) + phase) & 1; xx < w; xx += 2) {
        dot((x0 + xx).toDouble(), (y0 + yy).toDouble(), col);
      }
    }
  }

  void tri(double x0, double y0, double x1, double y1, double x2, double y2, Color col) {
    _path
      ..reset()
      ..moveTo(x0.roundToDouble(), y0.roundToDouble())
      ..lineTo(x1.roundToDouble(), y1.roundToDouble())
      ..lineTo(x2.roundToDouble(), y2.roundToDouble())
      ..close();
    c.drawPath(_path, _p..color = col);
  }

  void poly(List<double> pts, Color col) {
    _path
      ..reset()
      ..moveTo(pts[0].roundToDouble(), pts[1].roundToDouble());
    for (var i = 2; i < pts.length; i += 2) {
      _path.lineTo(pts[i].roundToDouble(), pts[i + 1].roundToDouble());
    }
    _path.close();
    c.drawPath(_path, _p..color = col);
  }

  /// One-pixel line (Bresenham).
  void line(double ax, double ay, double bx, double by, Color col) {
    var x0 = ax.round(), y0 = ay.round();
    final x1 = bx.round(), y1 = by.round();
    final dx = (x1 - x0).abs(), dy = -(y1 - y0).abs();
    final sx = x0 < x1 ? 1 : -1, sy = y0 < y1 ? 1 : -1;
    var err = dx + dy;
    while (true) {
      dot(x0.toDouble(), y0.toDouble(), col);
      if (x0 == x1 && y0 == y1) break;
      final e2 = 2 * err;
      if (e2 >= dy) {
        err += dy;
        x0 += sx;
      }
      if (e2 <= dx) {
        err += dx;
        y0 += sy;
      }
    }
  }

  /// Draws a sprite grid. [map] maps characters to colours; '.' is empty.
  void sprite(List<String> rows, double x, double y, Map<String, Color> map, {bool flip = false, double alpha = 1}) {
    final w = rows.first.length;
    for (var j = 0; j < rows.length; j++) {
      final row = rows[j];
      for (var i = 0; i < w; i++) {
        final ch = row[flip ? w - 1 - i : i];
        if (ch == '.') continue;
        final col = map[ch];
        if (col == null) continue;
        dot(x + i, y + j, alpha < 1 ? col.withValues(alpha: alpha) : col);
      }
    }
  }
}

/// Small deterministic random generator so procedural art never flickers.
class Rng {
  Rng(int seed) : _s = (seed * 2654435761) & 0x7fffffff;

  int _s;

  double next() {
    _s = (_s * 1103515245 + 12345) & 0x7fffffff;
    return _s / 0x7fffffff;
  }

  double range(double a, double b) => a + (b - a) * next();

  int irange(int a, int b) => a + (next() * (b - a + 1)).floor().clamp(0, b - a);

  bool chance(double p) => next() < p;
}

Color mix(Color a, Color b, double t) => Color.lerp(a, b, t.clamp(0.0, 1.0))!;
