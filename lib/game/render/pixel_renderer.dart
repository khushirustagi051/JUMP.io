import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../../contracts/game_contract.dart';
import '../level/level_data.dart';
import '../tiles/tile.dart';
import 'palette.dart';
import 'sprites.dart';

/// Anything drawn as a runner: the player or a ghost.
abstract interface class Body {
  double get x;
  double get y;
  double get z;
  bool get sliding;
  bool get airborne;
}

/// What the renderer needs to know about the world. The game simulation
/// implements it; so can a static scene for screenshots.
abstract interface class RenderScene {
  LevelData get level;

  /// Position in levelCatalog; tells are drawn from index 2.
  int get levelIndex;
  double get time;
  Body get player;

  /// The 3 tiles of a row, or an empty list.
  List<Tile> rowTiles(int row);

  /// True if this invisible tile was found earlier in the session.
  bool invisibleKnown(Tile tile);

  /// Ghost of the previous attempt, with its opacity (0–1), or null.
  Body? get ghost;
  double get ghostAlpha;

  /// Large centred text (countdown), or null.
  String? get bigText;

  /// In-world banner (Fake Finish "LEVEL COMPLETE!"), or null.
  String? get bannerText;

  /// Camera drop after landing, in world units.
  double get cameraDip;
}

/// Draws the world into a low-resolution image (180 px wide) and scales it
/// up with nearest-neighbour sampling, which gives the pixel-art look.
class PixelRenderer {
  static const int width = 180;
  static const double focal = 205;
  static const double rowsAhead = 36;
  static const double cameraHeight = 3.0;
  static const double cameraBack = 4.6;

  /// Horizon height as a share of the image height.
  static const double horizonShare = 0.31;

  final Paint _paint = Paint()..isAntiAlias = false;
  final Paint _line = Paint()
    ..isAntiAlias = false
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1;
  final Paint _blit = Paint()
    ..isAntiAlias = false
    ..filterQuality = FilterQuality.none;
  final Path _path = Path();
  final List<Tile> _order = [];
  final Map<String, TextPainter> _text = {};

  ui.Image? _last;
  LevelColors? _colors;
  LevelData? _colorsFor;

  int height = 320;
  double _horizon = 112;
  double camX = 0, camY = 2.2, camZ = 0;
  double _sx = 0, _sy = 0, _s = 0;

  /// Low-res height for a screen, so the image fills it with no bars.
  static int heightFor(ui.Size screen) {
    if (screen.width <= 0) return 320;
    return (width * screen.height / screen.width).round().clamp(240, 440);
  }

  LevelColors colorsFor(LevelData level) {
    if (!identical(level, _colorsFor)) {
      _colors = LevelColors.of(level.palette);
      _colorsFor = level;
    }
    return _colors!;
  }

  /// Renders [scene] and draws it over the whole [screen].
  void render(Canvas canvas, ui.Size screen, RenderScene scene, {Offset shake = Offset.zero}) {
    final img = renderImage(scene, heightFor(screen));
    final colors = colorsFor(scene.level);
    canvas.drawRect(Offset.zero & screen, _paint..color = colors.bg);
    final scale = math.min(screen.width / width, screen.height / height);
    final dw = width * scale, dh = height * scale;
    final dst = Rect.fromLTWH(
      (screen.width - dw) / 2 + shake.dx * scale,
      (screen.height - dh) / 2 + shake.dy * scale,
      dw,
      dh,
    );
    canvas.drawImageRect(img, Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()), dst, _blit);
    _last?.dispose();
    _last = img;
  }

  /// Renders [scene] into a [width] × [h] image.
  ui.Image renderImage(RenderScene scene, [int h = 320]) {
    height = h;
    _horizon = (h * horizonShare).roundToDouble();
    final rec = ui.PictureRecorder();
    final c = Canvas(rec, Rect.fromLTWH(0, 0, width.toDouble(), h.toDouble()));
    drawWorld(c, scene);
    final pic = rec.endRecording();
    final img = pic.toImageSync(width, h);
    pic.dispose();
    return img;
  }

  void dispose() {
    _last?.dispose();
    _last = null;
  }

  // ---------------------------------------------------------------- world

  void drawWorld(Canvas c, RenderScene s) {
    final col = colorsFor(s.level);
    final p = s.player;
    camX = p.x * 0.55;
    camY = cameraHeight + math.max(0, p.y) * 0.35 - s.cameraDip;
    camZ = p.z - cameraBack;

    _drawSky(c, col, s.time);

    final playerRow = p.z.floor();
    final ghost = s.ghost;
    final ghostRow = ghost?.z.floor();
    final first = playerRow + rowsAhead.toInt();
    final last = playerRow - 3;
    final checkpoints = s.level.checkpoints;
    final tells = s.levelIndex >= 2;

    for (var r = first; r >= last; r--) {
      final tiles = s.rowTiles(r);
      if (tiles.isNotEmpty) {
        final fog = _fog(r + 0.5);
        _order
          ..clear()
          ..addAll(tiles)
          ..sort((a, b) => (b.x - camX).abs().compareTo((a.x - camX).abs()));
        var fake = false;
        for (final t in _order) {
          if (t.code == TileCode.fakeFinish) fake = true;
          _drawTile(c, t, col, fog, s, tells);
        }
        for (final t in _order) {
          _drawFeature(c, t, col, fog, s);
        }
        // Gates behind the player would cover them, so skip those.
        final ahead = r + 0.5 > p.z - 0.2;
        if (ahead && checkpoints.contains(r)) {
          _drawGate(c, r + 0.5, col.good, col.good, LevelColors.darken(col.good, 0.35), false, fog);
        }
        if (ahead && (fake || r == s.level.finishRow)) {
          _drawGate(c, r + 0.5, LevelColors.white, LevelColors.white, LevelColors.ink, true, fog);
        }
      }
      if (ghost != null && ghostRow == r && s.ghostAlpha > 0) {
        _drawBody(c, ghost, s.time, alpha: s.ghostAlpha);
      }
      if (r == playerRow) _drawBody(c, p, s.time);
    }

    final banner = s.bannerText;
    if (banner != null) _drawText(c, banner, 8, col.accent, _horizon - 46);
    final big = s.bigText;
    if (big != null) _drawText(c, big, 16, LevelColors.white, _horizon + 4);
  }

  double _fog(double z) => (((z - camZ) - 12) / 24).clamp(0.0, 1.0) * 0.92;

  Color _f(Color c, double fog, Color bg) => fog <= 0 ? c : Color.lerp(c, bg, fog)!;

  void _drawSky(Canvas c, LevelColors col, double time) {
    final w = width.toDouble(), h = height.toDouble();
    c.drawRect(Rect.fromLTWH(0, 0, w, h), _paint..color = col.bg);
    // Glow bands just above the horizon.
    for (var i = 0; i < 6; i++) {
      final t = (6 - i) / 6;
      _paint.color = Color.lerp(col.bg, col.skyGlow, t * t * 0.55)!;
      c.drawRect(Rect.fromLTWH(0, _horizon - (i + 1) * 6, w, 6), _paint);
    }
    // Stars with a little parallax.
    _paint.color = col.star;
    var seed = 1337;
    for (var i = 0; i < 42; i++) {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      final sx = ((seed % 1000) / 1000 * (w + 40) - camX * 3) % w;
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      final sy = (seed % 1000) / 1000 * (_horizon - 44);
      final twinkle = ((time * 2 + i) % 7) < 0.4;
      if (!twinkle) c.drawRect(Rect.fromLTWH(sx.floorToDouble(), sy.floorToDouble(), 1, 1), _paint);
    }
    // The void below the horizon.
    c.drawRect(Rect.fromLTWH(0, _horizon, w, h - _horizon), _paint..color = col.voidColor);
  }

  // --------------------------------------------------------------- tiles

  bool _p(double x, double y, double z) {
    final dz = z - camZ;
    if (dz < 0.3) return false;
    _s = focal / dz;
    _sx = PixelRenderer.width / 2 + (x - camX) * _s;
    _sy = _horizon + (camY - y) * _s;
    return true;
  }

  bool _quad(Canvas c, Color color, double x0, double y0, double z0, double x1, double y1, double z1,
      double x2, double y2, double z2, double x3, double y3, double z3,
      {bool stroke = false}) {
    if (!_p(x0, y0, z0)) return false;
    _path
      ..reset()
      ..moveTo(_sx, _sy);
    if (!_p(x1, y1, z1)) return false;
    _path.lineTo(_sx, _sy);
    if (!_p(x2, y2, z2)) return false;
    _path.lineTo(_sx, _sy);
    if (!_p(x3, y3, z3)) return false;
    _path
      ..lineTo(_sx, _sy)
      ..close();
    if (stroke) {
      c.drawPath(_path, _line..color = color);
    } else {
      c.drawPath(_path, _paint..color = color);
    }
    return true;
  }

  void _drawTile(Canvas c, Tile t, LevelColors col, double fog, RenderScene s, bool tells) {
    const inset = 0.035;
    const thick = 0.32;
    final near = camZ + 0.45;
    var z0 = t.row + t.zStart + inset;
    final z1 = t.row + t.zEnd - inset;
    if (z1 <= near) return;
    if (z0 < near) z0 = near;

    final jitter = t.shake > 0 ? math.sin(s.time * 90 + t.row * 3.1) * 0.06 * t.shake : 0.0;
    final cx = t.x + jitter;
    const half = 0.5 - inset;
    final cr = math.cos(t.roll), sr = math.sin(t.roll);
    final lx = cx - half * cr, rx = cx + half * cr;
    final ly = t.y - half * sr, ry = t.y + half * sr;
    final bg = col.voidColor;

    if (!t.visible) {
      if (t.code == TileCode.invisible && s.invisibleKnown(t)) {
        _quad(c, _f(col.edge, fog, bg), lx, ly, z0, rx, ry, z0, rx, ry, z1, lx, ly, z1, stroke: true);
      }
      return;
    }

    final base = ((t.row + t.lane) & 1) == 0 ? col.tileA : col.tileB;
    final side = _f(col.side, fog, bg);
    if (lx > camX) _quad(c, side, lx, ly, z0, lx, ly, z1, lx, ly - thick, z1, lx, ly - thick, z0);
    if (rx < camX) _quad(c, side, rx, ry, z0, rx, ry, z1, rx, ry - thick, z1, rx, ry - thick, z0);
    _quad(c, _f(col.front, fog, bg), lx, ly, z0, rx, ry, z0, rx, ry - thick, z0, lx, ly - thick, z0);
    _quad(c, _f(base, fog, bg), lx, ly, z0, rx, ry, z0, rx, ry, z1, lx, ly, z1);
    // Bright front edge so rows read clearly.
    if (_p(lx, ly, z0)) {
      final ax = _sx, ay = _sy;
      if (_p(rx, ry, z0)) {
        c.drawLine(Offset(ax, ay), Offset(_sx, _sy), _line..color = _f(col.edge, fog, bg));
      }
    }

    if (tells) _drawTell(c, t, col, fog, cx);
  }

  void _drawTell(Canvas c, Tile t, LevelColors col, double fog, double cx) {
    final color = _f(col.tell, fog, col.voidColor);
    final z = t.row.toDouble();
    switch (t.code) {
      case TileCode.fakeConfidence: // a zig-zag crack
        _segment(c, color, cx - 0.25, t.y, z + 0.3, cx - 0.05, t.y, z + 0.45);
        _segment(c, color, cx - 0.05, t.y, z + 0.45, cx - 0.15, t.y, z + 0.6);
        _segment(c, color, cx - 0.15, t.y, z + 0.6, cx + 0.15, t.y, z + 0.75);
      case TileCode.halfGone: // a seam across the middle
        _segment(c, color, cx - 0.42, t.y, z + 0.5, cx + 0.42, t.y, z + 0.5);
      case TileCode.betrayal: // notches on the side it will slide to
        final dir = t.lane == 0 ? 1 : (t.lane == 2 ? -1 : (t.row.isEven ? -1 : 1));
        final ex = cx + dir * 0.4;
        _segment(c, color, ex, t.y, z + 0.3, ex, t.y, z + 0.7);
      case TileCode.delayedTroll: // a small rivet
        _quad(c, color, cx - 0.06, t.y, z + 0.44, cx + 0.06, t.y, z + 0.44, cx + 0.06, t.y, z + 0.56,
            cx - 0.06, t.y, z + 0.56);
      default:
        break;
    }
  }

  void _segment(Canvas c, Color color, double x0, double y0, double z0, double x1, double y1, double z1) {
    if (!_p(x0, y0, z0)) return;
    final ax = _sx, ay = _sy;
    if (!_p(x1, y1, z1)) return;
    c.drawLine(Offset(ax, ay), Offset(_sx, _sy), _line..color = color);
  }

  void _drawFeature(Canvas c, Tile t, LevelColors col, double fog, RenderScene s) {
    final bg = col.voidColor;
    final z = t.row.toDouble();
    if (z + 0.4 <= camZ + 0.45) return;
    switch (t.code) {
      case TileCode.barrier:
        final x0 = t.x - 0.42, x1 = t.x + 0.42;
        final d = _f(col.danger, fog, bg);
        _quad(c, LevelColors.darken(d, 0.25), x0, 0.72, z + 0.42, x1, 0.72, z + 0.42, x1, 0.72, z + 0.58, x0, 0.72, z + 0.58);
        _quad(c, d, x0, 0.72, z + 0.42, x1, 0.72, z + 0.42, x1, 0, z + 0.42, x0, 0, z + 0.42);
        _quad(c, _f(LevelColors.white, fog, bg), x0, 0.48, z + 0.42, x1, 0.48, z + 0.42, x1, 0.38, z + 0.42, x0, 0.38, z + 0.42);
      case TileCode.lowBar:
        final post = _f(LevelColors.darken(col.warm, 0.3), fog, bg);
        for (final px in [t.x - 0.46, t.x + 0.4]) {
          _quad(c, post, px, 1.0, z + 0.5, px + 0.06, 1.0, z + 0.5, px + 0.06, 0, z + 0.5, px, 0, z + 0.5);
        }
        _quad(c, _f(col.warm, fog, bg), t.x - 0.48, 0.98, z + 0.5, t.x + 0.48, 0.98, z + 0.5, t.x + 0.48, 0.6, z + 0.5,
            t.x - 0.48, 0.6, z + 0.5);
        _quad(c, _f(LevelColors.ink, fog, bg), t.x - 0.48, 0.82, z + 0.5, t.x + 0.48, 0.82, z + 0.5, t.x + 0.48, 0.76,
            z + 0.5, t.x - 0.48, 0.76, z + 0.5);
      case TileCode.gravity:
        if (!t.visible || !t.solid) break;
        final g = s.level.param(TileCode.gravity, 'gravity', 0.5);
        final up = g < 1;
        final pulse = (s.time * 3 + t.row) % 1.0 < 0.5;
        final color = _f(pulse ? col.accent : LevelColors.darken(col.accent, 0.3), fog, bg);
        for (final dz in [0.3, 0.65]) {
          final tip = up ? z + dz + 0.14 : z + dz - 0.14;
          final back = up ? z + dz - 0.06 : z + dz + 0.06;
          if (!_p(t.x, t.y, tip)) continue;
          final ax = _sx, ay = _sy;
          if (!_p(t.x - 0.22, t.y, back)) continue;
          final bx = _sx, by = _sy;
          if (!_p(t.x + 0.22, t.y, back)) continue;
          _path
            ..reset()
            ..moveTo(ax, ay)
            ..lineTo(bx, by)
            ..lineTo(_sx, _sy)
            ..close();
          c.drawPath(_path, _paint..color = color);
        }
      default:
        break;
    }
    if (t.trap == TrapKind.spikes && t.trapAnim > 0) {
      final color = _f(LevelColors.white, fog, bg);
      final hgt = 0.5 * t.trapAnim;
      for (final ox in [-0.32, 0.0, 0.32]) {
        if (!_p(t.x + ox - 0.13, t.y, z + 0.5)) continue;
        final ax = _sx, ay = _sy;
        if (!_p(t.x + ox, t.y + hgt, z + 0.5)) continue;
        final bx = _sx, by = _sy;
        if (!_p(t.x + ox + 0.13, t.y, z + 0.5)) continue;
        _path
          ..reset()
          ..moveTo(ax, ay)
          ..lineTo(bx, by)
          ..lineTo(_sx, _sy)
          ..close();
        c.drawPath(_path, _paint..color = color);
      }
    }
  }

  void _drawGate(Canvas c, double z, Color post, Color a, Color b, bool checker, double fog) {
    if (z <= camZ + 0.6) return;
    final bg = _colors!.voidColor;
    const x0 = -1.66, x1 = 1.66, top = 1.95, low = 1.5;
    final pc = _f(post, fog, bg);
    _quad(c, pc, x0, top, z, x0 + 0.1, top, z, x0 + 0.1, 0, z, x0, 0, z);
    _quad(c, pc, x1 - 0.1, top, z, x1, top, z, x1, 0, z, x1 - 0.1, 0, z);
    if (!checker) {
      _quad(c, _f(a, fog, bg), x0, top, z, x1, top, z, x1, low, z, x0, low, z);
      _quad(c, _f(b, fog, bg), x0, low + 0.1, z, x1, low + 0.1, z, x1, low, z, x0, low, z);
      return;
    }
    const cols = 12;
    const cw = (x1 - x0) / cols;
    const ch = (top - low) / 2;
    for (var i = 0; i < cols; i++) {
      for (var j = 0; j < 2; j++) {
        final color = _f(((i + j) & 1) == 0 ? a : b, fog, bg);
        final xa = x0 + i * cw, ya = top - j * ch;
        _quad(c, color, xa, ya, z, xa + cw, ya, z, xa + cw, ya - ch, z, xa, ya - ch, z);
      }
    }
  }

  // -------------------------------------------------------------- bodies

  void _drawBody(Canvas c, Body b, double time, {double alpha = 1}) {
    if (!_p(b.x, b.y, b.z)) return;
    final footX = _sx, footY = _sy, scale = _s;
    final ghost = alpha < 1;

    // Shadow on the track while in the air.
    if (b.y > 0.05 && b.y < 4 && !ghost && _p(b.x, 0, b.z)) {
      final w = (scale * 0.22).roundToDouble();
      c.drawRect(Rect.fromLTWH((_sx - w).roundToDouble(), _sy.roundToDouble() - 1, w * 2, 2),
          _paint..color = const Color(0x99000000));
    }

    final List<String> frame;
    if (b.sliding) {
      frame = RunnerSprites.slide;
    } else if (b.airborne) {
      frame = RunnerSprites.jump;
    } else {
      frame = ((time * 9).floor() & 1) == 0 ? RunnerSprites.runA : RunnerSprites.runB;
    }
    final cell = math.max(1.0, (scale * 0.95 / 12).roundToDouble());
    final x0 = (footX - 4 * cell).roundToDouble();
    final y0 = (footY - frame.length * cell).roundToDouble();

    // Dark outline first, then the colours.
    if (!ghost) {
      _paint.color = LevelColors.ink;
      for (var j = 0; j < frame.length; j++) {
        final line = frame[j];
        for (var i = 0; i < 8; i++) {
          if (line.codeUnitAt(i) == 46) continue; // '.'
          c.drawRect(Rect.fromLTWH(x0 + i * cell - 1, y0 + j * cell - 1, cell + 2, cell + 2), _paint);
        }
      }
    }
    for (var j = 0; j < frame.length; j++) {
      final line = frame[j];
      for (var i = 0; i < 8; i++) {
        final ch = line[i];
        if (ch == '.') continue;
        var color = RunnerSprites.colors[ch]!;
        if (ghost) {
          color = Color.lerp(color, const Color(0xFF9AD6FF), 0.65)!.withValues(alpha: alpha);
        }
        c.drawRect(Rect.fromLTWH(x0 + i * cell, y0 + j * cell, cell, cell), _paint..color = color);
      }
    }
  }

  // ---------------------------------------------------------------- text

  void _drawText(Canvas c, String text, double size, Color color, double y) {
    final key = '$text|$size|${color.toARGB32()}';
    final tp = _text.putIfAbsent(key, () {
      return TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(fontFamily: 'PressStart2P', fontSize: size, color: color, height: 1),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: width - 8);
    });
    final x = ((width - tp.width) / 2).roundToDouble();
    final shadowKey = '$key|shadow';
    final shadow = _text.putIfAbsent(shadowKey, () {
      return TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(fontFamily: 'PressStart2P', fontSize: size, color: LevelColors.ink, height: 1),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: width - 8);
    });
    shadow.paint(c, Offset(x + 1, y.roundToDouble() + 1));
    tp.paint(c, Offset(x, y.roundToDouble()));
  }
}
