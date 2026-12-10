import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../render/world_renderer.dart';
import '../side/scene.dart';
import '../side/side_renderer.dart';
import 'palette.dart';
import 'smooth_backdrop.dart';
import 'smooth_hero.dart';
import 'smooth_props.dart';

class _Baked {
  _Baked(this.key, this.image, this.bounds);
  final String key;
  final ui.Image image;
  final Rect bounds;
}

/// The smooth look: anti-aliased shapes, gradients, glow and fog, drawn at
/// full screen resolution. Uses the same world units and view size as the
/// pixel renderer, so gameplay is identical.
///
/// Anything that doesn't move is baked once into a full-resolution image:
/// the backdrop, the foreground frame, resting platforms and props.
class SmoothRenderer implements WorldRenderer {
  final Paint _img = Paint()
    ..isAntiAlias = true
    ..filterQuality = FilterQuality.medium;
  final Paint _p = Paint()..isAntiAlias = true;
  final Map<String, TextPainter> _text = {};

  ui.Image? _bg, _fg;
  String? _bgKey, _fgKey;
  final Map<Object, _Baked> _cache = {};
  final Set<Object> _seen = {};

  @override
  void dispose() {
    _bg?.dispose();
    _bg = null;
    _fg?.dispose();
    _fg = null;
    for (final e in _cache.values) {
      e.image.dispose();
    }
    _cache.clear();
  }

  static ui.Image _bake(int pw, int ph, void Function(Canvas c) draw) {
    final rec = ui.PictureRecorder();
    final c = Canvas(rec, Rect.fromLTWH(0, 0, pw.toDouble(), ph.toDouble()));
    draw(c);
    final pic = rec.endRecording();
    final img = pic.toImageSync(math.max(1, pw), math.max(1, ph));
    pic.dispose();
    return img;
  }

  /// Draws [owner] (world-space [bounds]) from the cache, baking it at
  /// [scale] pixels per world unit if [key] changed.
  void _cached(Canvas c, Object owner, String key, Rect bounds, double scale, void Function(Canvas c) draw) {
    _seen.add(owner);
    final fullKey = '$key|${scale.toStringAsFixed(2)}';
    var e = _cache[owner];
    if (e == null || e.key != fullKey) {
      e?.image.dispose();
      final img = _bake((bounds.width * scale).ceil(), (bounds.height * scale).ceil(), (cc) {
        cc.scale(scale);
        cc.translate(-bounds.left, -bounds.top);
        draw(cc);
      });
      e = _Baked(fullKey, img, bounds);
      _cache[owner] = e;
    }
    c.save();
    c.translate(e.bounds.left, e.bounds.top);
    c.scale(1 / scale);
    c.drawImage(e.image, Offset.zero, _img);
    c.restore();
  }

  @override
  void render(Canvas canvas, ui.Size screen, SideScene s, {double shakeX = 0, double shakeY = 0}) {
    final (wi, hi) = SideRenderer.viewFor(screen);
    final w = wi.toDouble(), h = hi.toDouble();
    final scale = math.min(screen.width / w, screen.height / h);
    final pal = SmoothPalette.forBiome(s.biome.name);
    final biome = s.biome.name;
    final pw = (w * scale).round(), ph = (h * scale).round();

    canvas.save();
    canvas.translate((screen.width - pw) / 2, (screen.height - ph) / 2);
    canvas.clipRect(Rect.fromLTWH(0, 0, pw.toDouble(), ph.toDouble()));
    canvas.translate(shakeX * scale, shakeY * scale);

    // Backdrop, baked at full resolution.
    final bgKey = '$biome|${s.seed}|$pw|$ph';
    if (bgKey != _bgKey || _bg == null) {
      _bg?.dispose();
      _bg = _bake(pw, ph, (c) {
        c.scale(scale);
        SmoothBackdrop.draw(c, pal, biome, w, h, s.seed);
      });
      _bgKey = bgKey;
    }
    canvas.drawImage(_bg!, Offset.zero, _img);

    canvas.scale(scale);
    canvas.save();
    canvas.translate(-s.camX, -s.camY);
    for (final z in s.gravityZones) {
      SmoothProps.gravityZone(canvas, pal, z, s.time);
    }
    _seen.clear();
    for (final p in s.plats) {
      final resting = p.crumble == 0 && p.slide == 0 && p.spin == 0 && !p.hidden && (p.spikes == 0 || p.spikes == 1);
      if (!resting) {
        SmoothProps.platform(canvas, pal, biome, p, s.time);
        continue;
      }
      _cached(
        canvas,
        p,
        '$biome|${p.trap}|${p.spikes}|${p.bloody}|${p.x}|${p.y}|${p.w}',
        Rect.fromLTWH(p.x - 14, p.y - 16, p.w + 28, p.h * 1.9 + 34),
        scale,
        (c) => SmoothProps.platform(c, pal, biome, p, 0),
      );
    }
    for (final d in s.decor) {
      _cached(canvas, d, biome, Rect.fromLTWH(d.x - 22, d.y - 46, 44, 72), scale, (c) => SmoothProps.decor(c, pal, d));
    }
    _cache.removeWhere((o, e) {
      if (_seen.contains(o)) return false;
      e.image.dispose();
      return true;
    });
    for (final sp in s.splats) {
      SmoothProps.splat(canvas, sp);
    }
    final ff = s.fakeFinish;
    if (ff != null) SmoothProps.flag(canvas, pal, ff.$1, ff.$2, s.time);
    for (final f in s.flags) {
      SmoothProps.flag(canvas, pal, f.$1, f.$2, s.time);
    }
    final hero = s.hero;
    if (hero != null) SmoothHero.draw(canvas, hero, s.time);
    for (final g in s.gibs) {
      SmoothProps.gib(canvas, g);
    }
    if (s.walls) _walls(canvas, pal, s, w, h);
    canvas.restore();

    SmoothBackdrop.particles(canvas, pal, biome, w, h, s.time, s.seed);

    // Foreground frame, baked at full resolution.
    final fgKey = '$biome|${s.seed}|$pw|$ph';
    if (fgKey != _fgKey || _fg == null) {
      _fg?.dispose();
      _fg = _bake(pw, ph, (c) {
        c.scale(scale);
        SmoothBackdrop.foreground(c, pal, biome, w, h, s.seed);
      });
      _fgKey = fgKey;
    }
    canvas.save();
    canvas.scale(1 / scale);
    canvas.drawImage(_fg!, Offset.zero, _img);
    canvas.restore();

    final banner = s.banner;
    if (banner != null) _drawText(canvas, banner, pal.glow, w, h * 0.36);
    canvas.restore();
  }

  void _walls(Canvas c, SmoothPalette pal, SideScene s, double w, double h) {
    const room = SideRenderer.roomWidth * 1.0;
    final top = s.camY - 4, height = h + 8;
    if (s.camX < 0) {
      final r = Rect.fromLTWH(s.camX - 2, top, -s.camX + 2, height);
      _p.shader = ui.Gradient.linear(r.centerLeft, r.centerRight, [pal.fg, Color.lerp(pal.fg, pal.near, 0.6)!]);
      c.drawRect(r, _p);
      _p.shader = null;
      c.drawRect(Rect.fromLTWH(-0.8, top, 0.8, height), _p..color = pal.rim.withValues(alpha: 0.18));
    }
    if (s.camX + w > room) {
      final r = Rect.fromLTWH(room, top, s.camX + w - room + 2, height);
      _p.shader = ui.Gradient.linear(r.centerLeft, r.centerRight, [Color.lerp(pal.fg, pal.near, 0.6)!, pal.fg]);
      c.drawRect(r, _p);
      _p.shader = null;
      c.drawRect(Rect.fromLTWH(room, top, 0.8, height), _p..color = pal.rim.withValues(alpha: 0.18));
    }
  }

  void _drawText(Canvas c, String text, Color color, double w, double y) {
    TextPainter painter(Color col, {List<Shadow>? shadows}) => TextPainter(
          text: TextSpan(
            text: text,
            style: TextStyle(
              fontFamily: 'Cinzel',
              fontSize: 13,
              fontVariations: const [ui.FontVariation('wght', 700)],
              letterSpacing: 2.2,
              color: col,
              height: 1,
              shadows: shadows,
            ),
          ),
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: w - 8);
    final key = '$text|${color.toARGB32()}';
    final tp = _text.putIfAbsent(
      key,
      () => painter(color, shadows: [Shadow(color: color.withValues(alpha: 0.6), blurRadius: 6), const Shadow(color: Color(0xCC000000), offset: Offset(0, 1), blurRadius: 2)]),
    );
    tp.paint(c, Offset((w - tp.width) / 2, y));
  }
}
