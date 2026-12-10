import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'backdrop.dart';
import 'hero.dart';
import 'props.dart';
import 'px.dart';
import 'scene.dart';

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
  }

  void drawWorld(Canvas c, SideScene s, int w, int h) {
    final g = Px(c);
    final b = s.biome;
    Backdrop.draw(g, b, w, h, s.time, s.seed);
    final cam = s.camY.roundToDouble();
    c.save();
    c.translate(0, -cam);
    for (final z in s.gravityZones) {
      Props.gravityZone(g, b, z, s.time);
    }
    for (final p in s.plats) {
      Props.platform(g, b, p, s.time);
    }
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
    Backdrop.foreground(g, b, w, h, s.seed);
    final banner = s.banner;
    if (banner != null) _drawText(c, banner, 8, b.glow, h * 0.16);
    Backdrop.vignette(g, b, w, h);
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
