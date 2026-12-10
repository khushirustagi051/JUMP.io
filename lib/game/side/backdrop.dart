import 'dart:math' as math;
import 'dart:ui';

import 'biome.dart';
import 'px.dart';

/// Parallax background layers: sky, sun, clouds, far silhouettes, mid
/// silhouettes and haze. Drawn behind the platforms.
abstract final class Backdrop {
  static void draw(Px g, Biome b, int w, int h, double time, int seed) {
    _sky(g, b, w, h);
    if (b.hasSun) _sun(g, b, w, h);
    _clouds(g, b, w, h, time, seed);
    switch (b.farStyle) {
      case FarStyle.mountains:
        _mountains(g, b, w, h, seed);
      case FarStyle.city:
        _city(g, b, w, h, seed);
      case FarStyle.cave:
        _cave(g, b, w, h, seed);
    }
    _haze(g, b, w, h, 0.5);
    switch (b.midStyle) {
      case MidStyle.trees:
        _trees(g, b, w, h, seed);
      case MidStyle.ruins:
        _ruins(g, b, w, h, seed);
      case MidStyle.crystals:
        _crystals(g, b, w, h, seed, time);
    }
    _haze(g, b, w, h, 0.72);
  }

  // ------------------------------------------------------------------ sky

  static Color _skyAt(Biome b, double t) {
    final s = b.sky;
    final f = t.clamp(0.0, 1.0) * (s.length - 1);
    final i = f.floor().clamp(0, s.length - 2);
    return mix(s[i], s[i + 1], f - i);
  }

  static void _sky(Px g, Biome b, int w, int h) {
    const steps = 14;
    final bandH = (h / steps).ceilToDouble();
    final colors = [for (var i = 0; i < steps; i++) _skyAt(b, i / (steps - 1))];
    for (var i = 0; i < steps; i++) {
      g.rect(0, i * bandH, w.toDouble(), bandH, colors[i]);
    }
    // Dither each band edge so the gradient reads as pixel art.
    for (var i = 1; i < steps; i++) {
      final y = i * bandH;
      g.checker(0, y, w.toDouble(), 2, colors[i - 1]);
      g.sparse(0, y - 2, w.toDouble(), 2, colors[i]);
    }
  }

  static void _sun(Px g, Biome b, int w, int h) {
    final cx = b.sunX * w, cy = b.sunY * h, r = b.sunR;
    final skyHere = _skyAt(b, b.sunY);
    g.ditherDisc(cx, cy, r + 16, mix(skyHere, b.sunGlow, 0.45));
    g.disc(cx, cy, r + 9, mix(skyHere, b.sunGlow, 0.35));
    g.ditherDisc(cx, cy, r + 9, mix(skyHere, b.sunGlow, 0.7));
    g.disc(cx, cy, r + 4, mix(skyHere, b.sunGlow, 0.7));
    g.disc(cx, cy, r, b.sunColor);
    // Thin cloud streaks across the lower half of the sun.
    for (var k = 0; k < 3; k++) {
      final y = cy + r * (0.25 + k * 0.28);
      final half = r * (1.25 - k * 0.12);
      g.rect(cx - half - 6, y, half * 2 + 12, 1 + (k & 1).toDouble(), mix(b.cloudShade, b.sunGlow, 0.3));
    }
  }

  static void _cloud(Px g, Biome b, double cx, double cy, double size, Rng rng) {
    final puffs = 4 + rng.irange(0, 3);
    final pts = <(double, double, double)>[];
    for (var i = 0; i < puffs; i++) {
      final dx = (i - (puffs - 1) / 2) * size * 0.9 + rng.range(-2, 2);
      final r = size * rng.range(0.7, 1.25) * (1 - ((i - (puffs - 1) / 2).abs() / puffs) * 0.6);
      pts.add((cx + dx, cy - r * 0.35, r));
    }
    for (final p in pts) {
      g.disc(p.$1, p.$2 + 2, p.$3, b.cloudShade);
    }
    for (final p in pts) {
      g.disc(p.$1 - 1, p.$2 - 1, p.$3 - 1, b.cloudLight);
    }
    // Flat shaded base.
    final left = pts.first.$1 - pts.first.$3, right = pts.last.$1 + pts.last.$3;
    g.rect(left, cy + 1, right - left, 2, b.cloudShade);
  }

  static void _clouds(Px g, Biome b, int w, int h, double time, int seed) {
    if (b.clouds == 0) return;
    final rng = Rng(seed * 31 + 7);
    for (var i = 0; i < b.clouds; i++) {
      final size = rng.range(4, 9);
      final drift = time * (1.5 + size * 0.2);
      final x = (rng.range(-20, w + 20.0) + drift) % (w + 60) - 30;
      final y = rng.range(h * 0.06, h * 0.42);
      _cloud(g, b, x, y, size, rng);
    }
  }

  // ------------------------------------------------------- far layer

  static void _mountains(Px g, Biome b, int w, int h, int seed) {
    final rng = Rng(seed * 13 + 3);
    final p1 = rng.range(0, 6), p2 = rng.range(0, 6), p3 = rng.range(0, 6);
    // Back range.
    for (var x = 0; x < w; x++) {
      final hh = h * 0.6 - 30 * math.sin(x * 0.021 + p1).abs() - 12 * math.sin(x * 0.067 + p2);
      g.rect(x.toDouble(), hh, 1, h - hh, b.farBack);
    }
    // Front range with sunlit rims.
    final heights = <double>[];
    for (var x = 0; x <= w; x++) {
      heights.add(
        (h * 0.68 - 26 * math.sin(x * 0.03 + p3).abs() - 9 * math.sin(x * 0.11 + p1) - 4 * math.sin(x * 0.37))
            .roundToDouble(),
      );
    }
    final sunPx = b.sunX * w;
    for (var x = 0; x < w; x++) {
      final hh = heights[x];
      g.rect(x.toDouble(), hh, 1, h - hh, b.far);
      final toward = x < sunPx ? x + 1 : x - 1;
      if (toward >= 0 && toward <= w && heights[toward] > hh) {
        g.rect(x.toDouble(), hh, 1, 2, b.farRim);
      }
    }
  }

  static void _city(Px g, Biome b, int w, int h, int seed) {
    final rng = Rng(seed * 17 + 5);
    final base = h * 0.74;
    for (var layer = 0; layer < 2; layer++) {
      final color = layer == 0 ? b.farBack : b.far;
      var x = -rng.range(0, 10);
      while (x < w) {
        final bw = rng.range(6, layer == 0 ? 14 : 18);
        final bh = rng.range(layer == 0 ? 60 : 30, layer == 0 ? 150 : 110);
        final top = base - bh + layer * 18;
        g.rect(x, top, bw, h - top, color);
        switch (rng.irange(0, 3)) {
          case 0: // crenellations
            for (var cx = x; cx < x + bw - 1; cx += 3) {
              g.rect(cx, top - 2, 2, 2, color);
            }
          case 1: // dome
            g.disc(x + bw / 2, top, bw / 2 - 1, color);
            g.rect(x + bw / 2, top - bw / 2 - 4, 1, 4, color);
          case 2: // spire
            g.tri(x, top, x + bw, top, x + bw / 2, top - bw * 1.6, color);
          default: // pointed tower roof
            g.tri(x - 1, top, x + bw + 1, top, x + bw / 2, top - bw * 0.8, color);
        }
        if (layer == 1) {
          // A few lit windows.
          for (var wy = top + 4; wy < base + 10; wy += 6) {
            for (var wx = x + 2; wx < x + bw - 2; wx += 4) {
              if (rng.chance(0.12)) g.rect(wx, wy, 1, 2, mix(b.far, b.lamp, 0.55));
            }
          }
          // Sunlit edge.
          g.rect(b.sunX * w < x ? x : x + bw - 1, top, 1, h - top, mix(color, b.farRim, 0.35));
        }
        x += bw + rng.range(-2, 5);
      }
    }
    // Birds.
    for (var i = 0; i < 6; i++) {
      final bx = rng.range(10, w - 10.0), by = rng.range(h * 0.1, h * 0.4);
      g.dot(bx - 1, by - 1, b.far);
      g.dot(bx, by, b.far);
      g.dot(bx + 1, by - 1, b.far);
    }
  }

  static void _cave(Px g, Biome b, int w, int h, int seed) {
    final rng = Rng(seed * 19 + 11);
    // Back ceiling and floor.
    for (var x = 0; x < w; x++) {
      final top = 26 + 14 * math.sin(x * 0.05 + seed) + 8 * math.sin(x * 0.17);
      g.rect(x.toDouble(), 0, 1, top, b.farBack);
      final floor = h * 0.8 - 10 * math.sin(x * 0.04 + seed * 2);
      g.rect(x.toDouble(), floor, 1, h - floor, b.farBack);
    }
    for (var i = 0; i < 9; i++) {
      final sx = rng.range(0, w.toDouble()), sw = rng.range(4, 10), sl = rng.range(30, 110);
      g.tri(sx - sw, 20, sx + sw, 20, sx + rng.range(-2, 2), 20 + sl, b.farBack);
    }
    // Front ceiling with long stalactites.
    for (var x = 0; x < w; x++) {
      final top = 12 + 8 * math.sin(x * 0.09 + seed * 3) + 5 * math.sin(x * 0.31);
      g.rect(x.toDouble(), 0, 1, top, b.far);
    }
    for (var i = 0; i < 8; i++) {
      final sx = rng.range(0, w.toDouble()), sw = rng.range(3, 7), sl = rng.range(25, 80);
      g.tri(sx - sw, 10, sx + sw, 10, sx, 10 + sl, b.far);
      g.line(sx - sw + 2, 12, sx - 1, 10 + sl - 6, mix(b.far, b.farRim, 0.4));
    }
    // Distant crystal glints.
    for (var i = 0; i < 14; i++) {
      final gx = rng.range(0, w.toDouble()), gy = rng.range(h * 0.15, h * 0.75);
      g.dot(gx, gy, b.farRim);
      if (rng.chance(0.4)) {
        g.dot(gx - 1, gy, mix(b.farBack, b.farRim, 0.5));
        g.dot(gx + 1, gy, mix(b.farBack, b.farRim, 0.5));
      }
    }
  }

  // ------------------------------------------------------- mid layer

  static void _trees(Px g, Biome b, int w, int h, int seed) {
    final rng = Rng(seed * 23 + 1);
    final base = h * 0.8;
    // Rolling hill.
    for (var x = 0; x < w; x++) {
      final hy = base - 8 * math.sin(x * 0.03 + seed) - 4 * math.sin(x * 0.09);
      g.rect(x.toDouble(), hy, 1, h - hy, b.mid);
    }
    final dir = b.sunX * w > w / 2 ? 1.0 : -1.0;
    final count = 4 + rng.irange(0, 2);
    for (var i = 0; i < count; i++) {
      final tx = (i + rng.range(0.1, 0.9)) * w / count;
      final th = rng.range(36, 80);
      final ty = base - 4 - th;
      g.rect(tx - 1, ty, 3, th + 6, b.mid);
      // Branches.
      g.line(tx, ty + th * 0.4, tx + dir * 8, ty + th * 0.25, b.mid);
      final puffs = <(double, double, double)>[];
      final n = 5 + rng.irange(0, 4);
      for (var k = 0; k < n; k++) {
        puffs.add((tx + rng.range(-14, 14), ty + rng.range(-12, 6), rng.range(6, 12)));
      }
      for (final p in puffs) {
        g.disc(p.$1 + dir, p.$2 - 1, p.$3, b.midRim);
      }
      for (final p in puffs) {
        g.disc(p.$1, p.$2, p.$3, b.mid);
      }
      // Speckled leaf texture on the lit side.
      for (var k = 0; k < 18; k++) {
        final p = puffs[k % puffs.length];
        g.dot(p.$1 + dir * rng.range(2, p.$3), p.$2 - rng.range(0, p.$3 * 0.8), mix(b.mid, b.midRim, 0.45));
      }
    }
  }

  static void _ruins(Px g, Biome b, int w, int h, int seed) {
    final rng = Rng(seed * 29 + 9);
    final base = h * 0.84;
    final flute = mix(b.mid, b.midRim, 0.18);
    final lit = mix(b.mid, b.midRim, 0.5);
    final sunLeft = b.sunX < 0.5;
    g.rect(0, base, w.toDouble(), h - base, b.mid);
    // An arch.
    final ax = rng.range(w * 0.45, w * 0.7), aw = rng.range(36, 50), ah = rng.range(90, 120);
    final pillar = 8.0;
    g.rect(ax, base - ah, pillar, ah, b.mid);
    g.rect(ax + aw - pillar, base - ah, pillar, ah, b.mid);
    final r = aw / 2;
    for (var dx = 0; dx < aw; dx++) {
      final off = (dx - r + 0.5).abs();
      final inner = r - pillar + 1;
      final cut = off < inner ? math.sqrt(inner * inner - off * off) : 0.0;
      final top = base - ah - 14;
      g.rect(ax + dx, top, 1, 14 + (inner - cut).clamp(0, 14), b.mid);
    }
    g.rect(sunLeft ? ax : ax + aw - 1, base - ah - 14, 1, ah + 14, lit);
    // Broken columns.
    for (var i = 0; i < 5; i++) {
      final cx = rng.range(-4, w - 6.0);
      if (cx > ax - 12 && cx < ax + aw + 4) continue;
      final cw = rng.range(7, 10), ch = rng.range(40, 140);
      final top = base - ch;
      g.rect(cx, top, cw, ch, b.mid);
      for (var fx = cx + 2; fx < cx + cw - 1; fx += 3) {
        g.rect(fx, top + 4, 1, ch - 8, flute);
      }
      // Jagged broken top.
      for (var jx = 0; jx < cw; jx++) {
        g.rect(cx + jx, top - rng.range(0, 6), 1, 6, b.mid);
      }
      if (rng.chance(0.5)) g.rect(cx - 2, top + 4, cw + 4, 3, b.mid);
      g.rect(sunLeft ? cx : cx + cw - 1, top, 1, ch, lit);
      // Hanging vines.
      for (var v = 0; v < 2; v++) {
        final vx = cx + rng.range(0, cw), vl = rng.range(6, 20);
        g.rect(vx, top + 4, 1, vl, mix(b.mid, const Color(0xFF3A5A3A), 0.5));
      }
    }
  }

  static void _crystals(Px g, Biome b, int w, int h, int seed, double time) {
    final rng = Rng(seed * 37 + 13);
    final base = h * 0.86;
    for (var x = 0; x < w; x++) {
      final fy = base - 6 * math.sin(x * 0.07 + seed) - 3 * math.sin(x * 0.23);
      g.rect(x.toDouble(), fy, 1, h - fy, b.mid);
    }
    // Rock pillars.
    for (var i = 0; i < 3; i++) {
      final px = rng.range(0, w - 20.0), pw = rng.range(10, 20);
      g.rect(px, 0, pw, h * rng.range(0.25, 0.4), b.mid);
      g.tri(px, h * 0.3, px + pw, h * 0.3, px + pw / 2, h * 0.48, b.mid);
    }
    // Glowing crystal clusters.
    for (var i = 0; i < 4; i++) {
      final cx = rng.range(10, w - 10.0);
      final glowCol = rng.chance(0.5) ? b.glow : b.midRim;
      g.ditherDisc(cx, base - 14, 16, glowCol.withValues(alpha: 0.12));
      g.disc(cx, base - 12, 9, glowCol.withValues(alpha: 0.07));
      for (var k = 0; k < 3 + rng.irange(0, 2); k++) {
        final x = cx + rng.range(-9, 9), ch = rng.range(12, 34), cw = rng.range(3, 6);
        final lean = rng.range(-4, 4);
        g.poly([x - cw, base, x + lean, base - ch, x + cw, base], mix(b.mid, glowCol, 0.45));
        g.line(x, base - 2, x + lean, base - ch + 2, mix(glowCol, const Color(0xFFFFFFFF), 0.3));
      }
    }
    // Hanging roots.
    for (var i = 0; i < 7; i++) {
      var rx = rng.range(0, w.toDouble());
      final len = rng.range(20, 70);
      for (var y = 0.0; y < len; y++) {
        rx += math.sin(y * 0.3 + i) * 0.35;
        g.dot(rx, y, b.mid);
      }
    }
  }

  // ------------------------------------------------------------- haze

  static void _haze(Px g, Biome b, int w, int h, double from) {
    final y0 = h * from;
    final rows = (h - y0) / 4;
    for (var i = 0; i < 4; i++) {
      final a = b.hazeAlpha * (0.35 + i * 0.22);
      g.rect(0, y0 + i * rows, w.toDouble(), rows + 1, b.haze.withValues(alpha: (a * 0.5).clamp(0.0, 1.0)));
    }
  }

  // ---------------------------------------------- particles and frame

  static void particles(Px g, Biome b, int w, int h, double time, int seed) {
    final rng = Rng(seed * 41 + 17);
    final n = b.drift == Drift.fireflies ? 26 : 16;
    for (var i = 0; i < n; i++) {
      final bx = rng.range(0, w.toDouble()), by = rng.range(0, h.toDouble());
      final speed = rng.range(0.5, 1.5);
      switch (b.drift) {
        case Drift.leaves:
          final x = (bx + time * 9 * speed + math.sin(time + i) * 4) % w;
          final y = (by + time * 14 * speed) % h;
          g.rect(x, y, 2, 1, b.particle);
          g.dot(x + 1, y + 1, mix(b.particle, b.midRim, 0.5));
        case Drift.embers:
          final x = (bx + math.sin(time * 0.8 + i) * 6) % w;
          final y = (by - time * 10 * speed) % h;
          g.dot(x, y, b.particle);
        case Drift.fireflies:
          final x = bx + math.sin(time * 0.7 * speed + i) * 8;
          final y = by + math.cos(time * 0.5 * speed + i * 2) * 6;
          final on = (math.sin(time * 2 + i * 1.7) + 1) / 2;
          g.ditherDisc(x, y, 3, b.particle.withValues(alpha: 0.25 * on));
          g.dot(x, y, b.particle.withValues(alpha: 0.4 + 0.6 * on));
      }
    }
  }

  static void foreground(Px g, Biome b, int w, int h, int seed) {
    final rng = Rng(seed * 43 + 19);
    // Grass blades in the bottom corners.
    for (var side = 0; side < 2; side++) {
      for (var i = 0; i < 26; i++) {
        final x = side == 0 ? rng.range(0, 34) : w - rng.range(0, 34);
        final len = rng.range(6, 26) * (1 - (side == 0 ? x : w - x) / 40);
        g.line(x, h.toDouble(), x + rng.range(-3, 3), h - len, b.fg);
      }
    }
    // Hanging vines from the top corners (not in the open meadow sky).
    if (b.midStyle != MidStyle.trees) {
      for (var i = 0; i < 6; i++) {
        var x = i < 3 ? rng.range(0, 26) : w - rng.range(0, 26);
        final len = rng.range(20, 70);
        for (var y = 0.0; y < len; y++) {
          x += math.sin(y * 0.2 + i) * 0.4;
          g.rect(x, y, 2, 1, b.fg);
        }
        g.disc(x, len, 2, b.fg);
      }
    }
  }

  static void vignette(Px g, Biome b, int w, int h) {
    if (b.vignette <= 0) return;
    for (var i = 0; i < 6; i++) {
      final a = b.vignette * (1 - i / 6) * 0.55;
      final col = const Color(0xFF000000).withValues(alpha: a);
      final t = 3.0 + i * 1.0;
      final o = i * 3.0;
      g.rect(o, o, w - 2 * o, t, col);
      g.rect(o, h - o - t, w - 2 * o, t, col);
      g.rect(o, o + t, t, h - 2 * o - 2 * t, col);
      g.rect(w - o - t, o + t, t, h - 2 * o - 2 * t, col);
    }
  }
}
