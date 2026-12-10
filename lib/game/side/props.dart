import 'dart:math' as math;
import 'dart:ui';

import '../../contracts/game_contract.dart';
import 'biome.dart';
import 'px.dart';
import 'scene.dart';

const _steel = Color(0xFFD0D0E0);
const _steelDark = Color(0xFF6A6A84);
const _blood = Color(0xFFB0182A);
const _bloodDark = Color(0xFF6A0E1C);
const _bone = Color(0xFFE8E0CC);

/// Platforms, traps and decorations, in the biome's materials.
abstract final class Props {
  // ------------------------------------------------------------ platforms

  static void platform(Px g, Biome b, Plat p, double time) {
    if (p.hidden) {
      if (p.found) _outline(g, b, p);
      return;
    }
    final c = g.c;
    if (p.trap == TileCode.spinCycle) {
      c.save();
      c.translate((p.x + p.w / 2).roundToDouble(), (p.y + p.h / 2).roundToDouble());
      c.rotate(p.spin);
      _body(g, b, Plat(-p.w / 2, -p.h / 2, p.w, p.h, seed: p.seed), time, plank: true);
      c.restore();
      return;
    }
    if (p.trap == TileCode.wall) {
      _stone(g, b, p.x.roundToDouble(), p.y.roundToDouble(), p.w, p.h, Rng(p.seed * 7 + 3));
      return;
    }
    if (p.trap == TileCode.betrayal && p.slide != 0) _speedLines(g, b, p);
    final crumbling = p.crumble > 0 && (p.trap == TileCode.fakeConfidence || p.trap == TileCode.halfGone);
    if (!crumbling) {
      _body(g, b, Plat(p.x + p.slide, p.y, p.w, p.h, seed: p.seed), time);
    } else {
      _crumbled(g, b, p, time);
    }
    if (p.trap == TileCode.delayedTroll || p.spikes > 0) _spikes(g, b, p);
  }

  static void _body(Px g, Biome b, Plat p, double time, {bool plank = false}) {
    final rng = Rng(p.seed * 7 + p.w.toInt() * 13 + p.h.toInt());
    final x = p.x.roundToDouble(), y = p.y.roundToDouble(), w = p.w, h = p.h;
    if (plank) {
      _plank(g, b, x, y, w, h, rng);
      return;
    }
    switch (b.ground) {
      case Ground.grass:
        _island(g, b, x, y, w, h, rng);
      case Ground.stone:
        _stone(g, b, x, y, w, h, rng);
      case Ground.rock:
        _rock(g, b, x, y, w, h, rng, time);
    }
  }

  /// Floating grassy island with a dirt underside and hanging roots.
  static void _island(Px g, Biome b, double x, double y, double w, double h, Rng rng) {
    // Underside bulge.
    for (var xx = 0; xx < w; xx++) {
      final centre = 1 - ((xx - w / 2).abs() / (w / 2));
      final extra = (centre * h * 0.7 + rng.range(0, 3)).roundToDouble();
      g.rect(x + xx, y + h - 1, 1, extra + 1, b.bodyDark);
      g.dot(x + xx, y + h + extra, b.outline);
    }
    g.rect(x, y, w, h, b.body);
    // Pebbles and soil texture.
    for (var i = 0; i < w * h / 10; i++) {
      final px = x + rng.range(1, w - 2), py = y + rng.range(4, h - 1);
      g.dot(px, py, rng.chance(0.5) ? b.bodyLight : b.bodyDark);
    }
    // Roots.
    for (var i = 0; i < (w / 14).ceil(); i++) {
      var rx = x + rng.range(4, w - 4);
      final len = rng.range(4, 12);
      for (var yy = 0.0; yy < len; yy++) {
        rx += rng.range(-0.6, 0.6);
        g.dot(rx, y + h + yy, b.bodyDark);
      }
    }
    // Sides.
    g.rect(x - 1, y + 1, 1, h - 1, b.outline);
    g.rect(x + w, y + 1, 1, h - 1, b.outline);
    // Grass top with overhang and tufts.
    g.rect(x - 1, y, w + 2, 4, b.top);
    g.rect(x, y, w, 1, b.topLight);
    g.rect(x, y + 4, w, 1, b.bodyDark);
    for (var xx = 0; xx < w; xx += 1) {
      if (rng.chance(0.3)) g.rect(x + xx, y + 4, 1, rng.irange(1, 3).toDouble(), b.top);
      if (rng.chance(0.35)) {
        final len = rng.irange(1, 3).toDouble();
        g.rect(x + xx, y - len, 1, len, rng.chance(0.5) ? b.top : b.topLight);
      }
    }
  }

  /// Ruined stone bricks with moss.
  static void _stone(Px g, Biome b, double x, double y, double w, double h, Rng rng) {
    g.rect(x, y, w, h, b.body);
    for (var row = 0; row * 4 < h; row++) {
      final ry = y + row * 4;
      g.rect(x, ry + 3, w, 1, b.bodyDark);
      final off = (row & 1) * 4.0;
      for (var bx = x - off; bx < x + w; bx += 8) {
        if (bx > x) g.rect(bx, ry, 1, 3, b.bodyDark);
        g.rect(math.max(bx + 1, x), ry, 2, 1, b.bodyLight);
      }
    }
    for (var i = 0; i < w * h / 24; i++) {
      g.dot(x + rng.range(0, w - 1), y + rng.range(2, h - 1), b.bodyDark);
    }
    // Broken underside.
    for (var xx = 0; xx < w; xx++) {
      final d = rng.chance(0.3) ? rng.irange(1, 3).toDouble() : 0.0;
      g.rect(x + xx, y + h, 1, d, b.bodyDark);
      g.dot(x + xx, y + h + d, b.outline);
    }
    g.rect(x - 1, y, 1, h, b.outline);
    g.rect(x + w, y, 1, h, b.outline);
    // Moss on top, patchy, with hanging strands.
    g.rect(x, y - 1, w, 1, b.outline);
    final phase = rng.range(0, 6);
    for (var xx = 0; xx < w; xx++) {
      final mossy = math.sin(xx * 0.25 + phase) > -0.3;
      if (mossy) {
        g.rect(x + xx, y - 1, 1, 2, b.top);
        if (rng.chance(0.3)) g.dot(x + xx, y - 2, b.topLight);
        if (rng.chance(0.12)) g.rect(x + xx, y + 1, 1, rng.irange(2, 6).toDouble(), b.top);
      } else {
        g.dot(x + xx, y, b.bodyLight);
      }
    }
  }

  /// Dark cave rock with glowing moss and crystal shards.
  static void _rock(Px g, Biome b, double x, double y, double w, double h, Rng rng, double time) {
    // Irregular top and underside.
    for (var xx = 0; xx < w; xx++) {
      final bump = (math.sin(xx * 0.5 + rng.range(0, 1)) * 1.2).roundToDouble();
      final under = (1 - ((xx - w / 2).abs() / (w / 2))) * h * 0.8 + rng.range(0, 3);
      g.rect(x + xx, y - bump, 1, h + under + bump, b.body);
      g.dot(x + xx, y + h + under, b.outline);
      if (rng.chance(0.25)) g.dot(x + xx, y + rng.range(3, h + under - 1), b.bodyLight);
      if (rng.chance(0.25)) g.dot(x + xx, y + rng.range(3, h + under - 1), b.bodyDark);
    }
    g.rect(x - 1, y, 1, h, b.outline);
    g.rect(x + w, y, 1, h, b.outline);
    // Glowing moss rim.
    g.rect(x, y, w, 1, b.top);
    for (var xx = 0; xx < w; xx++) {
      if (rng.chance(0.4)) g.dot(x + xx, y - 1, b.top);
      if (rng.chance(0.15)) {
        g.dot(x + xx, y - 2, b.topLight);
        g.ditherDisc(x + xx, y - 2, 3, b.top.withValues(alpha: 0.35));
      }
      if (rng.chance(0.1)) g.rect(x + xx, y + 1, 1, rng.irange(2, 7).toDouble(), b.top.withValues(alpha: 0.8));
    }
    // A crystal shard on one end.
    if (w > 20) {
      final cx = rng.chance(0.5) ? x + 3 : x + w - 4;
      final pulse = 0.5 + 0.5 * math.sin(time * 2 + x);
      g.ditherDisc(cx, y - 4, 7, b.glow.withValues(alpha: 0.25 + 0.2 * pulse));
      g.poly([cx - 2, y, cx, y - 9, cx + 2, y], mix(b.glow, const Color(0xFF3A6AA8), 0.35));
      g.line(cx, y - 1, cx, y - 7, mix(b.glow, const Color(0xFFFFFFFF), 0.5));
    }
  }

  /// Wooden plank used by the Spin Cycle.
  static void _plank(Px g, Biome b, double x, double y, double w, double h, Rng rng) {
    const wood = Color(0xFF8A5A3A), woodLight = Color(0xFFB07A4E), woodDark = Color(0xFF4E301E);
    g.rect(x - 1, y - 1, w + 2, h + 2, b.outline);
    g.rect(x, y, w, h, wood);
    g.rect(x, y, w, 1, woodLight);
    for (var px = x + 7; px < x + w; px += 8) {
      g.rect(px, y, 1, h, woodDark);
    }
    g.rect(x + 2, y + h / 2, 1, 1, _steel);
    g.rect(x + w - 3, y + h / 2, 1, 1, _steel);
    // Axle.
    g.disc(x + w / 2, y + h / 2, 2, _steelDark);
  }

  static void _speedLines(Px g, Biome b, Plat p) {
    final dir = p.slide.sign;
    for (var i = 0; i < 4; i++) {
      final ly = p.y + 2 + i * (p.h / 4);
      final len = 10 + i * 4.0;
      final start = dir > 0 ? p.x + p.slide - len - 2 : p.x + p.slide + p.w + 2;
      g.rect(start, ly, len, 1, b.topLight.withValues(alpha: 0.55 - i * 0.1));
    }
    // Dust puff where it left.
    final dx = dir > 0 ? p.x + p.slide - 4 : p.x + p.slide + p.w + 4;
    g.ditherDisc(dx, p.y + p.h / 2, 4, b.bodyLight.withValues(alpha: 0.6));
  }

  /// Crumbling platform: pieces separate and fall.
  static void _crumbled(Px g, Biome b, Plat p, double time) {
    final c = g.c;
    final half = p.trap == TileCode.halfGone;
    final pieces = half ? 3 : 5;
    final solidW = half ? p.w / 2 : 0.0;
    // Where the falling part starts, and where the part that stays starts.
    final fallX = half && p.keepRight ? p.x : p.x + solidW;
    final keepX = half && p.keepRight ? p.x + p.w / 2 : p.x - 2;
    if (half) {
      c.save();
      c.clipRect(Rect.fromLTWH(keepX, p.y - 8, solidW + 2, p.h + 30));
      _body(g, b, p, time);
      c.restore();
    }
    final pw = (p.w - solidW) / pieces;
    final rng = Rng(p.seed + 99);
    for (var i = 0; i < pieces; i++) {
      final px = fallX + i * pw;
      final drop = p.crumble * (10 + rng.range(0, 26)) * (0.6 + (i % 2) * 0.6);
      final shift = p.crumble * rng.range(-3, 3);
      c.save();
      c.clipRect(Rect.fromLTWH(px, p.y - 8, pw, p.h + 30));
      c.translate(shift.roundToDouble(), drop.roundToDouble());
      _body(g, b, p, time);
      c.restore();
      // Crack shadow at the seam.
      if (i > 0 || half) g.rect(px, p.y, 1, p.h, b.outline);
    }
    // Dust and debris.
    for (var i = 0; i < 14; i++) {
      final dx = fallX + rng.range(0, p.w - solidW);
      final dy = p.y + p.h + p.crumble * rng.range(4, 40);
      g.rect(dx, dy, rng.chance(0.3) ? 2 : 1, 1, rng.chance(0.5) ? b.bodyDark : b.bodyLight);
    }
  }

  static void _spikes(Px g, Biome b, Plat p) {
    final h = 6 * p.spikes;
    if (h < 1) return;
    for (var sx = p.x + 1; sx + 4 <= p.x + p.w; sx += 5) {
      g.tri(sx, p.y, sx + 4, p.y, sx + 2, p.y - h, _steel);
      g.line(sx + 2, p.y - h + 1, sx + 3, p.y - 1, _steelDark);
      if (p.bloody) {
        g.rect(sx + 1, p.y - h + 1, 2, 2, _blood);
        g.dot(sx + 2, p.y - h, _blood);
      }
    }
  }

  static void _outline(Px g, Biome b, Plat p) {
    final col = b.glow.withValues(alpha: 0.85);
    for (var xx = 0.0; xx < p.w; xx += 2) {
      g.dot(p.x + xx, p.y, col);
      g.dot(p.x + xx, p.y + p.h - 1, col.withValues(alpha: 0.5));
    }
    for (var yy = 0.0; yy < p.h; yy += 2) {
      g.dot(p.x, p.y + yy, col);
      g.dot(p.x + p.w - 1, p.y + yy, col);
    }
  }

  // ----------------------------------------------------------- effects

  static void gravityZone(Px g, Biome b, (double, double, double, double) z, double time) {
    final (x, y, w, h) = z;
    g.rect(x, y, w, h, b.glow.withValues(alpha: 0.07));
    g.sparse(x, y, w, h, b.glow.withValues(alpha: 0.10), phase: (time * 8).floor());
    final rng = Rng(x.toInt() * 3 + 1);
    for (var i = 0; i < 18; i++) {
      final px = x + rng.range(1, w - 2);
      final py = y + h - ((rng.range(0, h) + time * 22) % h);
      g.dot(px, py, b.glow);
      g.dot(px, py + 1, b.glow.withValues(alpha: 0.4));
    }
    // Upward chevrons.
    for (var cy = y + h - 20; cy > y + 6; cy -= 26) {
      final oy = (cy - (time * 14) % 26).roundToDouble();
      final cx = x + w / 2;
      g.line(cx - 4, oy + 4, cx, oy, b.glow.withValues(alpha: 0.7));
      g.line(cx, oy, cx + 4, oy + 4, b.glow.withValues(alpha: 0.7));
    }
  }

  static void finishFlag(Px g, Biome b, double x, double y, double time) {
    g.ditherDisc(x + 6, y - 22, 16, b.glow.withValues(alpha: 0.25));
    g.rect(x, y - 30, 2, 30, const Color(0xFFE8E0CC));
    g.rect(x - 1, y - 32, 4, 2, const Color(0xFFFFD27A));
    for (var i = 0; i < 14; i++) {
      final wave = (math.sin(time * 6 - i * 0.6) * 1.5).roundToDouble();
      for (var j = 0; j < 9; j++) {
        final on = ((i ~/ 3) + (j ~/ 3)) & 1;
        g.dot(x + 2 + i, y - 29 + j + wave, on == 0 ? const Color(0xFFF4F4F4) : const Color(0xFF14111E));
      }
    }
  }

  // ---------------------------------------------------------- decorations

  static void decor(Px g, Biome b, Decor d, double time) {
    final rng = Rng(d.seed * 5 + d.x.toInt());
    final x = d.x.roundToDouble(), y = d.y.roundToDouble();
    switch (d.kind) {
      case DecorKind.lantern:
        final flicker = 0.85 + 0.15 * math.sin(time * 9 + x);
        g.ditherDisc(x, y - 24, 18, b.lamp.withValues(alpha: 0.22 * flicker));
        g.disc(x, y - 24, 9, b.lamp.withValues(alpha: 0.12 * flicker));
        g.rect(x - 1, y - 22, 2, 22, b.outline);
        g.rect(x - 2, y - 1, 4, 1, b.outline);
        g.rect(x - 3, y - 28, 6, 7, b.outline);
        g.rect(x - 2, y - 27, 4, 5, b.lamp);
        g.rect(x - 1, y - 26, 1, 2, const Color(0xFFFFFFFF));
        g.rect(x - 2, y - 30, 4, 2, b.outline);
      case DecorKind.sign:
        const wood = Color(0xFF9A6A42), dark = Color(0xFF5A3A22);
        g.rect(x - 1, y - 16, 2, 16, dark);
        g.poly([x - 7, y - 18, x + 5, y - 18, x + 9, y - 15, x + 5, y - 12, x - 7, y - 12], wood);
        g.rect(x - 7, y - 12, 12, 1, dark);
        g.line(x - 3, y - 15, x + 3, y - 15, dark);
      case DecorKind.flowers:
        for (var i = 0; i < 5; i++) {
          final fx = x + rng.range(-6, 6);
          final fh = rng.irange(2, 4).toDouble();
          g.rect(fx, y - fh, 1, fh, b.top);
          final petal = [
            const Color(0xFFFF7A9A),
            const Color(0xFFFFE08A),
            const Color(0xFFFFFFFF),
            const Color(0xFFB08AFF),
          ][rng.irange(0, 3)];
          g.dot(fx, y - fh - 1, petal);
          if (rng.chance(0.5)) g.dot(fx + 1, y - fh, petal);
        }
      case DecorKind.mushroom:
        g.rect(x - 1, y - 3, 2, 3, const Color(0xFFF0E6D6));
        g.rect(x - 3, y - 5, 6, 2, const Color(0xFFE04848));
        g.rect(x - 2, y - 6, 4, 1, const Color(0xFFE04848));
        g.dot(x - 1, y - 5, const Color(0xFFFFFFFF));
        g.dot(x + 1, y - 6, const Color(0xFFFFFFFF));
      case DecorKind.skull:
        g.rect(x - 3, y - 5, 6, 4, _bone);
        g.rect(x - 2, y - 1, 4, 1, _bone);
        g.dot(x - 2, y - 4, b.outline);
        g.dot(x + 1, y - 4, b.outline);
        g.rect(x + 4, y - 1, 5, 1, _bone);
        g.rect(x + 3, y - 2, 1, 2, _bone);
      case DecorKind.banner:
        const red = Color(0xFF8A1E2E), redLight = Color(0xFFB83A44);
        g.rect(x - 6, y, 12, 1, b.outline);
        g.rect(x - 5, y + 1, 10, 15, red);
        g.rect(x - 5, y + 1, 1, 18, redLight);
        g.tri(x - 5, y + 16, x, y + 16, x - 5, y + 21, red);
        g.tri(x, y + 16, x + 5, y + 16, x + 5, y + 21, red);
        g.rect(x - 1, y + 6, 2, 4, const Color(0xFFFFC870));
      case DecorKind.crystal:
        g.ditherDisc(x, y - 6, 9, b.glow.withValues(alpha: 0.3));
        g.poly([x - 3, y, x - 1, y - 11, x + 1, y - 9, x + 3, y], mix(b.glow, const Color(0xFF3A5AA8), 0.3));
        g.line(x - 1, y - 1, x - 1, y - 9, const Color(0xFFFFFFFF));
        g.poly([x + 2, y, x + 5, y - 6, x + 6, y], mix(b.glow, const Color(0xFF3A5AA8), 0.5));
      case DecorKind.grave:
        g.rect(x - 4, y - 9, 8, 9, b.bodyLight);
        g.rect(x - 3, y - 10, 6, 1, b.bodyLight);
        g.rect(x - 4, y - 9, 1, 9, b.bodyDark);
        g.rect(x - 1, y - 7, 2, 1, b.bodyDark);
        g.rect(x - 2, y - 6, 4, 1, b.bodyDark);
      case DecorKind.bush:
        g.disc(x - 3, y - 3, 3, b.top);
        g.disc(x + 2, y - 4, 4, b.top);
        g.dot(x + 1, y - 6, b.topLight);
        g.dot(x - 3, y - 5, b.topLight);
    }
  }

  // --------------------------------------------------------------- gore

  static void splat(Px g, Splat s) {
    g.rect(s.x, s.y, s.w, 1, _blood);
    g.rect(s.x + 1, s.y - 1, s.w - 2, 1, _bloodDark);
    if (s.drip > 0) g.rect(s.x + s.w / 2, s.y + 1, 1, s.drip, _blood);
  }

  static void gib(Px g, Gib gib) {
    final col = switch (gib.kind) {
      0 => const Color(0xFF2B2440),
      1 => const Color(0xFFE43B44),
      2 => const Color(0xFFF2ECE4),
      _ => _blood,
    };
    g.rect(gib.x, gib.y, gib.size, gib.size, col);
    if (gib.kind != 3 && gib.size > 1) g.dot(gib.x, gib.y + gib.size - 1, _bloodDark);
  }
}
