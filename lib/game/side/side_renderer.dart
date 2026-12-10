import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'backdrop.dart';
import 'biome.dart';
import 'hero.dart';
import 'props.dart';
import 'px.dart';
import 'scene.dart';

class _CachedPlat {
  _CachedPlat(this.key, this.image, this.dx, this.dy);
  final String key;
  final ui.Image image;
  final double dx, dy;
}

/// Draws a side-view room into a low-resolution image (180 px wide) and
/// scales it up with nearest-neighbour sampling for crisp pixel art.
class SideRenderer {
  static const int width = 180;

  final Paint _blit = Paint()
    ..isAntiAlias = false
    ..filterQuality = FilterQuality.none;
  final Map<String, TextPainter> _text = {};
  ui.Image? _last;

  /// Low-res height for a screen so the image fills it.
  static int heightFor(ui.Size screen) {
    if (screen.width <= 0) return 390;
    return (width * screen.height / screen.width).round().clamp(300, 440);
  }

  void render(Canvas canvas, ui.Size screen, SideScene scene, {double shakeX = 0, double shakeY = 0}) {
    final h = heightFor(screen);
    final img = renderImage(scene, h);
    final scale = math.min(screen.width / width, screen.height / h);
    final dw = width * scale, dh = h * scale;
    final dst = Rect.fromLTWH(
      (screen.width - dw) / 2 + (shakeX * scale).roundToDouble(),
      (screen.height - dh) / 2 + (shakeY * scale).roundToDouble(),
      dw,
      dh,
    );
    canvas.drawRect(Offset.zero & screen, Paint()..color = scene.biome.fg);
    canvas.drawImageRect(img, Rect.fromLTWH(0, 0, width.toDouble(), h.toDouble()), dst, _blit);
    _last?.dispose();
    _last = img;
  }

  ui.Image renderImage(SideScene scene, int h) {
    final rec = ui.PictureRecorder();
    final c = Canvas(rec, Rect.fromLTWH(0, 0, width.toDouble(), h.toDouble()));
    drawWorld(c, scene, width, h);
    final pic = rec.endRecording();
    final img = pic.toImageSync(width, h);
    pic.dispose();
    return img;
  }

  void dispose() {
    _last?.dispose();
    _last = null;
    _bg?.dispose();
    _bg = null;
    _fg?.dispose();
    _fg = null;
    for (final e in _platCache.values) {
      e.image.dispose();
    }
    _platCache.clear();
  }

  // ------------------------------------------------------------- caches
  //
  // The art is drawn pixel by pixel, which is far too many draw calls to
  // repeat every frame on a phone. Slow-changing layers are rendered to
  // images and reused.

  static ui.Image _bake(int w, int h, void Function(Canvas c) draw) {
    final rec = ui.PictureRecorder();
    final c = Canvas(rec, Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()));
    draw(c);
    final pic = rec.endRecording();
    final img = pic.toImageSync(w, h);
    pic.dispose();
    return img;
  }

  ui.Image? _bg, _fg;
  String? _bgKey, _fgKey;
  final Map<Plat, _CachedPlat> _platCache = {};
  final Set<Plat> _seen = {};

  /// Backdrop, re-rendered 10 times a second (clouds drift, crystals pulse).
  ui.Image _background(SideScene s, int w, int h) {
    final key = '${s.biome.name}|${s.seed}|$w|$h|${(s.time * 10).floor()}';
    if (key != _bgKey || _bg == null) {
      _bg?.dispose();
      _bg = _bake(w, h, (c) => Backdrop.draw(Px(c), s.biome, w, h, s.time, s.seed));
      _bgKey = key;
    }
    return _bg!;
  }

  /// Foreground silhouettes and vignette never change for a room.
  ui.Image _foreground(SideScene s, int w, int h) {
    final key = '${s.biome.name}|${s.seed}|$w|$h';
    if (key != _fgKey || _fg == null) {
      _fg?.dispose();
      _fg = _bake(w, h, (c) {
        final g = Px(c);
        Backdrop.foreground(g, s.biome, w, h, s.seed);
        Backdrop.vignette(g, s.biome, w, h);
      });
      _fgKey = key;
    }
    return _fg!;
  }

  /// A platform at rest is drawn once and reused; moving or breaking ones
  /// are drawn live.
  void _platform(Canvas c, Px g, Biome b, Plat p, double time) {
    final resting = p.crumble == 0 && p.slide == 0 && p.spin == 0 && !p.hidden && (p.spikes == 0 || p.spikes == 1);
    _seen.add(p);
    if (!resting) {
      _platCache.remove(p)?.image.dispose();
      Props.platform(g, b, p, time);
      return;
    }
    final key = '${b.name}|${p.trap}|${p.spikes}|${p.bloody}|${p.x}|${p.y}';
    var e = _platCache[p];
    if (e == null || e.key != key) {
      e?.image.dispose();
      const pad = 16.0;
      final ox = p.x - pad, oy = p.y - pad;
      final iw = (p.w + pad * 2).ceil(), ih = (p.h * 1.9 + pad * 2 + 8).ceil();
      final img = _bake(iw, ih, (cc) {
        cc.translate(-ox, -oy);
        Props.platform(Px(cc), b, p, time);
      });
      e = _CachedPlat(key, img, ox, oy);
      _platCache[p] = e;
    }
    c.drawImage(e.image, Offset(e.dx, e.dy), _blit);
  }

  void drawWorld(Canvas c, SideScene s, int w, int h) {
    final g = Px(c);
    final b = s.biome;
    c.drawImage(_background(s, w, h), Offset.zero, _blit);
    final cam = s.camY.roundToDouble();
    c.save();
    c.translate(0, -cam);
    for (final z in s.gravityZones) {
      Props.gravityZone(g, b, z, s.time);
    }
    _seen.clear();
    for (final p in s.plats) {
      _platform(c, g, b, p, s.time);
    }
    // Forget platforms that left the screen.
    _platCache.removeWhere((p, e) {
      if (_seen.contains(p)) return false;
      e.image.dispose();
      return true;
    });
    for (final d in s.decor) {
      Props.decor(g, b, d, s.time);
    }
    for (final sp in s.splats) {
      Props.splat(g, sp);
    }
    final flag = s.fakeFinish;
    if (flag != null) Props.finishFlag(g, b, flag.$1, flag.$2, s.time);
    for (final f in s.flags) {
      Props.finishFlag(g, b, f.$1, f.$2, s.time);
    }
    final hero = s.hero;
    if (hero != null) HeroArt.draw(g, hero, s.time);
    for (final gib in s.gibs) {
      Props.gib(g, gib);
    }
    c.restore();
    Backdrop.particles(g, b, w, h, s.time, s.seed);
    c.drawImage(_foreground(s, w, h), Offset.zero, _blit);
    final banner = s.banner;
    if (banner != null) _drawText(c, banner, 8, b.glow, h * 0.16);
  }

  void _drawText(Canvas c, String text, double size, Color color, double y) {
    TextPainter painter(Color col) => TextPainter(
          text: TextSpan(
            text: text,
            style: TextStyle(fontFamily: 'PressStart2P', fontSize: size, color: col, height: 1),
          ),
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: width - 8);
    final key = '$text|$size|${color.toARGB32()}';
    final tp = _text.putIfAbsent(key, () => painter(color));
    final shadow = _text.putIfAbsent('$key|s', () => painter(const Color(0xFF0B0910)));
    final x = ((width - tp.width) / 2).roundToDouble();
    shadow.paint(c, Offset(x + 1, y.roundToDouble() + 1));
    tp.paint(c, Offset(x, y.roundToDouble()));
  }
}
