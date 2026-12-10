import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../render/world_renderer.dart';
import 'backdrop.dart';
import 'biome.dart';
import 'hero.dart';
import 'props.dart';
import 'px.dart';
import 'scene.dart';

class _Baked {
  _Baked(this.key, this.image, this.dx, this.dy);
  final String key;
  final ui.Image image;
  final double dx, dy;
}

/// Draws the world in low-resolution pixels, scaled straight onto the screen
/// with no smoothing, so pixels stay crisp.
///
/// The art is drawn pixel by pixel, far too many draw calls to repeat every
/// frame on a phone, so everything that doesn't move is baked into images
/// once: the backdrop, the foreground frame, resting platforms and props.
class SideRenderer implements WorldRenderer {
  /// The playable room, in low-res pixels (24 x 12 cells of 15 px).
  static const int roomWidth = 360;
  static const int roomHeight = 180;

  /// The smallest view: the room plus a strip above and below.
  static const int minViewWidth = roomWidth;
  static const int minViewHeight = 196;

  final Paint _blit = Paint()
    ..isAntiAlias = false
    ..filterQuality = FilterQuality.none;
  final Map<String, TextPainter> _text = {};

  /// Low-res view size for a screen: the room always fits, and the view
  /// widens or heightens to match the screen's shape.
  static (int, int) viewFor(ui.Size screen) {
    final aspect = (screen.width > 0 && screen.height > 0) ? screen.width / screen.height : 16 / 9;
    if (aspect >= minViewWidth / minViewHeight) {
      return ((minViewHeight * aspect).round(), minViewHeight);
    }
    return (minViewWidth, (minViewWidth / aspect).round());
  }

  @override
  void render(Canvas canvas, ui.Size screen, SideScene scene, {double shakeX = 0, double shakeY = 0}) {
    final (w, h) = viewFor(screen);
    final scale = math.min(screen.width / w, screen.height / h);
    canvas.save();
    canvas.translate((screen.width - w * scale) / 2, (screen.height - h * scale) / 2);
    canvas.scale(scale);
    canvas.clipRect(Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()));
    canvas.translate(shakeX, shakeY);
    drawWorld(canvas, scene, w, h);
    canvas.restore();
  }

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

  // ------------------------------------------------------------- caches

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
  final Map<Object, _Baked> _cache = {};
  final Set<Object> _seen = {};

  ui.Image _background(SideScene s, int w, int h) {
    final key = '${s.biome.name}|${s.seed}|$w|$h';
    if (key != _bgKey || _bg == null) {
      _bg?.dispose();
      _bg = _bake(w, h, (c) => Backdrop.draw(Px(c), s.biome, w, h, 0, s.seed));
      _bgKey = key;
    }
    return _bg!;
  }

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

  /// Draws [owner] from the cache (baking it first if [key] changed).
  void _cached(Canvas c, Object owner, String key, Rect bounds, void Function(Px g) draw) {
    _seen.add(owner);
    var e = _cache[owner];
    if (e == null || e.key != key) {
      e?.image.dispose();
      final img = _bake(bounds.width.ceil(), bounds.height.ceil(), (cc) {
        cc.translate(-bounds.left, -bounds.top);
        draw(Px(cc));
      });
      e = _Baked(key, img, bounds.left, bounds.top);
      _cache[owner] = e;
    }
    c.drawImage(e.image, Offset(e.dx, e.dy), _blit);
  }

  void _platform(Canvas c, Px g, Biome b, Plat p, double time) {
    final resting = p.crumble == 0 && p.slide == 0 && p.spin == 0 && !p.hidden && (p.spikes == 0 || p.spikes == 1);
    if (!resting) {
      Props.platform(g, b, p, time);
      return;
    }
    const pad = 16.0;
    _cached(
      c,
      p,
      '${b.name}|${p.trap}|${p.spikes}|${p.bloody}|${p.x}|${p.y}|${p.w}',
      Rect.fromLTWH(p.x - pad, p.y - pad, p.w + pad * 2, p.h * 1.9 + pad * 2 + 8),
      (pg) => Props.platform(pg, b, p, time),
    );
  }

  void drawWorld(Canvas c, SideScene s, int w, int h) {
    final g = Px(c);
    final b = s.biome;
    c.drawImage(_background(s, w, h), Offset.zero, _blit);
    c.save();
    c.translate(-s.camX.roundToDouble(), -s.camY.roundToDouble());
    for (final z in s.gravityZones) {
      Props.gravityZone(g, b, z, s.time);
    }
    _seen.clear();
    for (final p in s.plats) {
      _platform(c, g, b, p, s.time);
    }
    for (final d in s.decor) {
      _cached(c, d, b.name, Rect.fromLTWH(d.x - 20, d.y - 44, 40, 70), (pg) => Props.decor(pg, b, d, 0));
    }
    _cache.removeWhere((o, e) {
      if (_seen.contains(o)) return false;
      e.image.dispose();
      return true;
    });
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
    // Rock walls beyond the edges of the room.
    if (s.walls) {
      final top = s.camY - 4, height = h + 8.0;
      final l = s.roomLeft, rr = s.roomLeft + roomWidth;
      if (s.wallLeft && s.camX < l) {
        g.rect(s.camX - 2, top, l - s.camX + 2, height, b.fg);
        g.rect(l - 1, top, 1, height, b.outline);
      }
      if (s.wallRight && s.camX + w > rr) {
        g.rect(rr, top, s.camX + w - rr + 2, height, b.fg);
        g.rect(rr, top, 1, height, b.outline);
      }
    }
    c.restore();
    Backdrop.particles(g, b, w, h, s.time, s.seed);
    c.drawImage(_foreground(s, w, h), Offset.zero, _blit);
    final banner = s.banner;
    if (banner != null) _drawText(c, banner, 8, b.glow, w, h * 0.36);
  }

  void _drawText(Canvas c, String text, double size, Color color, int w, double y) {
    TextPainter painter(Color col) => TextPainter(
          text: TextSpan(
            text: text,
            style: TextStyle(fontFamily: 'PressStart2P', fontSize: size, color: col, height: 1),
          ),
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: w - 8);
    final key = '$text|$size|${color.toARGB32()}';
    final tp = _text.putIfAbsent(key, () => painter(color));
    final shadow = _text.putIfAbsent('$key|s', () => painter(const Color(0xFF0B0910)));
    final x = ((w - tp.width) / 2).roundToDouble();
    shadow.paint(c, Offset(x + 1, y.roundToDouble() + 1));
    tp.paint(c, Offset(x, y.roundToDouble()));
  }
}
