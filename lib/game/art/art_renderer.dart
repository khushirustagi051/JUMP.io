import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../../contracts/game_contract.dart';
import '../../ui/style.dart';
import '../render/world_renderer.dart';
import '../side/scene.dart';
import '../side/side_renderer.dart';
import 'art_assets.dart';

/// Draws the world with the asset-book art: painted backdrops, platform
/// pieces cut from the biome sheets, and the hero's animation frames.
///
/// Gameplay is unchanged: platforms are still grid rectangles, and each one
/// is dressed with the sheet piece that fits it best.
class ArtRenderer implements WorldRenderer {
  ArtRenderer(this.art);

  final ArtAssets art;

  /// World units per sheet pixel for platforms (a 450 px slab = 6 cells).
  static const double _platScale = 0.2;

  /// World units per hero-sheet pixel (a 117 px walk frame = 20 units).
  static const double _heroScale = 22 / 117;

  final Paint _img = Paint()
    ..isAntiAlias = false
    ..filterQuality = FilterQuality.low;
  final Paint _p = Paint()..isAntiAlias = true;
  final Paint _outline = Paint()
    ..filterQuality = FilterQuality.low
    ..colorFilter = const ColorFilter.mode(Color(0x33FFF2DC), BlendMode.srcIn);
  final Paint _dead = Paint()
    ..filterQuality = FilterQuality.low
    ..colorFilter = const ColorFilter.matrix(<double>[
      0.72, 0, 0, 0, 0, //
      0, 0.68, 0, 0, 0, //
      0, 0, 0.74, 0, 0, //
      0, 0, 0, 0.95, 0,
    ]);
  final Map<String, TextPainter> _text = {};
  final SideRenderer _fallback = SideRenderer();

  ui.Image? _bg;
  String? _bgKey;

  @override
  void dispose() {
    _bg?.dispose();
    _bg = null;
    _fallback.dispose();
  }

  @override
  void render(Canvas canvas, ui.Size screen, SideScene s, {double shakeX = 0, double shakeY = 0}) {
    final (wi, hi) = SideRenderer.viewFor(screen);
    final w = wi.toDouble(), h = hi.toDouble();
    final scale = math.min(screen.width / w, screen.height / h);
    final pw = (w * scale).round(), ph = (h * scale).round();
    final biome = art.forBiome(s.biome.name);
    _tintFor(s.biome.name);

    canvas.save();
    canvas.translate((screen.width - pw) / 2, (screen.height - ph) / 2);
    canvas.clipRect(Rect.fromLTWH(0, 0, pw.toDouble(), ph.toDouble()));
    canvas.drawImage(_backdrop(biome, s, pw, ph), Offset.zero, _img);
    canvas.translate(shakeX * scale, shakeY * scale);
    canvas.scale(scale);

    canvas.save();
    canvas.translate(-s.camX, -s.camY);
    for (final z in s.gravityZones) {
      _gravityZone(canvas, z, s.time);
    }
    for (final p in s.plats) {
      _platform(canvas, biome, p);
    }
    for (final d in s.decor) {
      if (d.kind == DecorKind.lantern) _checkpoint(canvas, biome, d);
    }
    for (final (x, y, facing) in s.corpses) {
      _corpse(canvas, x, y, facing);
    }
    for (final sp in s.splats) {
      _splat(canvas, sp);
    }
    final ff = s.fakeFinish;
    if (ff != null) _flag(canvas, ff.$1, ff.$2, s.time);
    for (final f in s.flags) {
      _flag(canvas, f.$1, f.$2, s.time);
    }
    for (final (x, y, r, a) in s.dust) {
      canvas.drawCircle(Offset(x, y - r * 0.4), r, _p..color = Color.fromRGBO(226, 214, 196, a));
    }
    final hero = s.hero;
    if (hero != null) _hero(canvas, hero, s.time);
    for (final g in s.gibs) {
      _gib(canvas, g);
    }
    if (s.walls) _walls(canvas, s, w, h);
    canvas.restore();

    _vignette(canvas, w, h);
    final banner = s.banner;
    if (banner != null) _drawText(canvas, banner, w, h * 0.36);
    canvas.restore();
  }

  // ------------------------------------------------------------ backdrop

  /// The painting scaled to cover the view, pushed back a little so the
  /// platforms read clearly. Baked once per biome and screen size.
  ui.Image _backdrop(BiomeArt b, SideScene s, int pw, int ph) {
    final key = '${s.biome.name}|$pw|$ph';
    if (key == _bgKey && _bg != null) return _bg!;
    _bg?.dispose();
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    final img = b.backdrop;
    final iw = img.width.toDouble(), ih = img.height.toDouble();
    final cover = math.max(pw / iw, ph / ih);
    final sw = pw / cover, sh = ph / cover;
    final src = Rect.fromLTWH((iw - sw) / 2, (ih - sh) / 2, sw, sh);
    // Soften, dim and desaturate the painting so it sits behind the play
    // area and its own ledges don't read as platforms.
    final soft = Paint()
      ..filterQuality = FilterQuality.medium
      ..imageFilter = ui.ImageFilter.blur(sigmaX: pw / 900, sigmaY: pw / 900)
      ..colorFilter = const ColorFilter.matrix(<double>[
        0.62, 0.1, 0.03, 0, 0, //
        0.06, 0.66, 0.03, 0, 0, //
        0.06, 0.1, 0.6, 0, 0, //
        0, 0, 0, 1, 0,
      ]);
    c.drawImageRect(img, src, Rect.fromLTWH(0, 0, pw.toDouble(), ph.toDouble()), soft);
    final dim = Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(0, ph.toDouble()),
        [const Color(0x33000000), const Color(0x1A000000), const Color(0x66000000)],
        [0, 0.5, 1],
      );
    c.drawRect(Rect.fromLTWH(0, 0, pw.toDouble(), ph.toDouble()), dim);
    final pic = rec.endRecording();
    _bg = pic.toImageSync(pw, ph);
    pic.dispose();
    _bgKey = key;
    return _bg!;
  }

  void _vignette(Canvas c, double w, double h) {
    _p.shader = ui.Gradient.radial(
      Offset(w / 2, h / 2),
      w * 0.72,
      [const Color(0x00000000), const Color(0x00000000), const Color(0x73000000)],
      [0, 0.6, 1],
    );
    c.drawRect(Rect.fromLTWH(0, 0, w, h), _p);
    _p.shader = null;
  }

  // ----------------------------------------------------------- platforms

  /// The sheet pieces that dress a platform [w] wide: the best-fitting
  /// piece, or several side by side for long ones.
  List<(PlatSprite, double)> _pieces(BiomeArt b, double w, int seed) {
    final plats = b.platforms;
    final widest = plats.last.slab * _platScale;
    final n = math.max(1, (w / (widest * 1.15)).ceil());
    final each = w / n;
    // Rank by how little stretching each piece needs; vary among the best two.
    final ranked = [...plats]
      ..sort((a, c) {
        double cost(PlatSprite p) => (math.log(each / (p.slab * _platScale))).abs();
        return cost(a).compareTo(cost(c));
      });
    return [for (var i = 0; i < n; i++) (ranked[(seed + i) % math.min(2, ranked.length)], each)];
  }

  /// Draws [p]'s dressing with its slab spanning x..x+w and its surface at y.
  void _dress(Canvas c, BiomeArt b, double x, double y, double w, int seed) {
    var cx = x;
    for (final (sp, each) in _pieces(b, w, seed)) {
      final sx = each / sp.slab;
      const sy = _platScale;
      final dst = Rect.fromLTWH(cx - sp.left * sx, y - sp.surface * sy, sp.src.width * sx, sp.src.height * sy);
      c.drawImageRect(b.sheet, sp.src, dst, _img);
      cx += each;
    }
  }

  void _platform(Canvas c, BiomeArt b, Plat p) {
    if (p.hidden) return; // Invisible: no hint at all.
    if (p.trap == TileCode.wall) {
      _wall(c, b, p);
      return;
    }
    if (p.trap == TileCode.spikes && art.spikes != null) {
      _spikeStrip(c, p);
      return;
    }
    if (p.trap == TileCode.spinCycle && p.spin != 0) {
      c.save();
      c.translate(p.x + p.w / 2, p.y + 2);
      c.rotate(p.spin);
      _dress(c, b, -p.w / 2, -2, p.w, p.seed);
      c.restore();
      return;
    }
    final crumbling = p.crumble > 0 && (p.trap == TileCode.fakeConfidence || p.trap == TileCode.halfGone);
    if (!crumbling) {
      _dress(c, b, p.x + p.slide, p.y, p.w, p.seed);
    } else {
      _crumbled(c, b, p);
    }
    if (p.trap == TileCode.delayedTroll || p.spikes > 0) {
      if (art.spikes != null) {
        _popSpikes(c, p);
      } else {
        _spikes(c, p);
      }
    }
  }

  // ------------------------------------------------------------ spikes

  /// World units per spike-sheet pixel: a spike stands 11 units tall.
  double get _spikeK => 11 / art.spikes!.surface;

  /// The spikes are carved from Fallen Kingdom stone; tint them per biome.
  Paint get _spikePaint => _spikeTint;
  Paint _spikeTint = Paint()..filterQuality = FilterQuality.low;
  Paint _flagTint = Paint()..filterQuality = FilterQuality.low;
  String _spikeBiome = '';
  void _tintFor(String biome) {
    if (biome == _spikeBiome) return;
    _spikeBiome = biome;
    // The flag's red cloth and pale stone are recoloured to sit in each biome.
    _flagTint = Paint()
      ..filterQuality = FilterQuality.low
      ..colorFilter = switch (biome) {
        'Blue Ruins' => const ColorFilter.matrix(<double>[
          0.26, 0.11, 0.08, 0, 0, //
          0.3, 0.34, 0.08, 0, 0, //
          0.64, 0.15, 0.26, 0, 0, //
          0, 0, 0, 1, 0,
        ]),
        'Hollow Depths' || 'Corrupted Sanctum' => const ColorFilter.matrix(<double>[
          0.6, 0.08, 0.12, 0, 0, //
          0.2, 0.28, 0.12, 0, 0, //
          0.44, 0.12, 0.48, 0, 0, //
          0, 0, 0, 1, 0,
        ]),
        _ => null,
      };
    _spikeTint = Paint()
      ..filterQuality = FilterQuality.low
      ..colorFilter = switch (biome) {
        'Blue Ruins' => const ColorFilter.matrix(<double>[
          0.4,
          0.05,
          0,
          0,
          0,
          0,
          0.72,
          0.08,
          0,
          0,
          0.05,
          0.25,
          1.05,
          0,
          0,
          0,
          0,
          0,
          1,
          0,
        ]),
        'Clockwork Cathedral' => const ColorFilter.matrix(<double>[
          0.85,
          0.05,
          0,
          0,
          0,
          0,
          0.62,
          0,
          0,
          0,
          0,
          0,
          0.55,
          0,
          0,
          0,
          0,
          0,
          1,
          0,
        ]),
        'Hollow Depths' || 'Corrupted Sanctum' => const ColorFilter.matrix(<double>[
          0.8,
          0,
          0.05,
          0,
          0,
          0,
          0.55,
          0,
          0,
          0,
          0.1,
          0,
          1.0,
          0,
          0,
          0,
          0,
          0,
          1,
          0,
        ]),
        _ => null,
      };
  }

  /// A spike floor: the stone strip with spikes, one spike at a time.
  void _spikeStrip(Canvas c, Plat p) {
    final sp = art.spikes!;
    final (ux, uw) = sp.unit!;
    final k = _spikeK;
    final n = math.max(1, (p.w / (uw * k)).round());
    final each = p.w / n;
    final src = Rect.fromLTWH(ux, 0, uw, sp.image.height.toDouble());
    for (var i = 0; i < n; i++) {
      c.drawImageRect(
        sp.image,
        src,
        Rect.fromLTWH(p.x + p.slide + i * each, p.y - sp.surface * k, each, sp.image.height * k),
        _spikePaint,
      );
      if (p.bloody) _bloodTip(c, p.x + p.slide + i * each + each / 2, p.y - sp.surface * k);
    }
  }

  /// Spikes shooting up out of a platform (Delayed Troll, Long Game).
  void _popSpikes(Canvas c, Plat p) {
    final sp = art.spikes!;
    final (ux, uw) = sp.unit!;
    final k = _spikeK;
    final h = sp.surface * k * p.spikes;
    if (h < 0.5) return;
    final n = math.max(1, (p.w / (uw * k)).round());
    final each = p.w / n;
    final src = Rect.fromLTWH(ux, 0, uw, sp.surface);
    for (var i = 0; i < n; i++) {
      final x = p.x + p.slide + i * each;
      c.save();
      c.clipRect(Rect.fromLTWH(x, p.y - h, each, h + 0.5));
      c.drawImageRect(
        sp.image,
        src,
        Rect.fromLTWH(x, p.y - sp.surface * k + (sp.surface * k - h), each, sp.surface * k),
        _spikePaint,
      );
      c.restore();
      if (p.bloody && p.spikes >= 1) _bloodTip(c, x + each / 2, p.y - sp.surface * k);
    }
  }

  void _bloodTip(Canvas c, double x, double y) {
    c.drawPath(
      Path()
        ..moveTo(x - 1.2, y + 3.5)
        ..lineTo(x, y + 0.3)
        ..lineTo(x + 1.2, y + 3.5)
        ..close(),
      _p..color = const Color(0xFF9A1226),
    );
    c.drawCircle(Offset(x + 0.5, y + 5), 0.6, _p);
  }

  void _crumbled(Canvas c, BiomeArt b, Plat p) {
    final half = p.trap == TileCode.halfGone;
    final pieces = half ? 3 : 4;
    final solidW = half ? p.w / 2 : 0.0;
    final fallX = half && p.keepRight ? p.x : p.x + solidW;
    final keepX = half && p.keepRight ? p.x + p.w / 2 : p.x - 30;
    if (half) {
      c.save();
      c.clipRect(Rect.fromLTWH(keepX, p.y - 30, solidW + (p.keepRight ? 30 : 30), 80));
      _dress(c, b, p.x, p.y, p.w, p.seed);
      c.restore();
    }
    final pw = (p.w - solidW) / pieces;
    for (var i = 0; i < pieces; i++) {
      final px = fallX + i * pw;
      final r = math.sin((p.seed + i) * 12.9898) * 0.5;
      final drop = p.crumble * p.crumble * (26 + 20 * (i.isOdd ? 1 : 0.4));
      c.save();
      c.translate(px + pw / 2, p.y + drop);
      c.rotate(p.crumble * r);
      c.translate(-(px + pw / 2), -p.y);
      c.clipRect(Rect.fromLTWH(px, p.y - 30, pw, 80));
      _dress(c, b, p.x, p.y, p.w, p.seed);
      c.restore();
    }
  }

  void _wall(Canvas c, BiomeArt b, Plat p) {
    final block = b.parts['block'];
    if (block == null) {
      // No block on this sheet: stack the narrowest platform piece.
      for (var y = p.y; y < p.y + p.h - 0.5; y += 15) {
        _dress(c, b, p.x, y, p.w, p.seed);
      }
      return;
    }
    for (var y = p.y; y < p.y + p.h - 0.5; y += 15) {
      for (var x = p.x; x < p.x + p.w - 0.5; x += 15) {
        c.drawImageRect(b.sheet, block, Rect.fromLTWH(x, y, 15, 15), _img);
      }
    }
  }

  void _spikes(Canvas c, Plat p) {
    final h = 6.5 * p.spikes;
    if (h < 0.5) return;
    const steel = Color(0xFFD8DCEA), dark = Color(0xFF4A4E66), blood = Color(0xFFA0142A);
    for (var sx = p.x + p.slide + 0.8; sx + 4 <= p.x + p.slide + p.w; sx += 4.6) {
      final path = Path()
        ..moveTo(sx, p.y + 1)
        ..lineTo(sx + 2, p.y - h)
        ..lineTo(sx + 4, p.y + 1)
        ..close();
      _p.shader = ui.Gradient.linear(Offset(sx, 0), Offset(sx + 4, 0), [steel, dark]);
      c.drawPath(path, _p);
      _p.shader = null;
      if (p.bloody) {
        c.drawPath(
          Path()
            ..moveTo(sx + 1.1, p.y - h * 0.45)
            ..lineTo(sx + 2, p.y - h)
            ..lineTo(sx + 2.9, p.y - h * 0.45)
            ..close(),
          _p..color = blood,
        );
      }
    }
  }

  // ------------------------------------------------------------- props

  /// Checkpoint: a stone pillar from the biome sheet with a glowing orb.
  void _checkpoint(Canvas c, BiomeArt b, Decor d) {
    final pillar = b.parts['pillar'];
    if (pillar != null) {
      final s = 16 / pillar.height;
      c.drawImageRect(b.sheet, pillar, Rect.fromLTWH(d.x - pillar.width * s / 2, d.y - 16, pillar.width * s, 16), _img);
    }
    final o = Offset(d.x, d.y - 21);
    _p.shader = ui.Gradient.radial(o, 14, [const Color(0x88FFE6A0), const Color(0x00FFE6A0)]);
    c.drawCircle(o, 14, _p);
    _p.shader = null;
    c.drawCircle(o, 2.6, _p..color = const Color(0xFFFFF1C8));
  }

  void _flag(Canvas c, double x, double y, double time) {
    final fl = art.flag;
    if (fl != null) {
      // The asset-book flag: 32 units tall, pole planted at (x, y).
      final k = 32 / fl.image.height;
      _p.shader = ui.Gradient.radial(Offset(x + 8, y - 20), 20, [const Color(0x44FFE29A), const Color(0x00FFE29A)]);
      c.drawCircle(Offset(x + 8, y - 20), 20, _p);
      _p.shader = null;
      final img = fl.image;
      c.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        Rect.fromLTWH(x + 0.7 - fl.anchor.dx * k, y - fl.anchor.dy * k + 1, img.width * k, img.height * k),
        _flagTint,
      );
      return;
    }
    _p.shader = ui.Gradient.radial(Offset(x + 6, y - 22), 18, [const Color(0x55FFE29A), const Color(0x00FFE29A)]);
    c.drawCircle(Offset(x + 6, y - 22), 18, _p);
    _p.shader = null;
    c.drawRect(Rect.fromLTWH(x, y - 30, 1.4, 30), _p..color = const Color(0xFFE6DECB));
    c.drawCircle(Offset(x + 0.7, y - 31), 1.3, _p..color = const Color(0xFFFFD27A));
    final cloth = Path()..moveTo(x + 1.4, y - 29);
    for (var i = 0; i <= 14; i++) {
      cloth.lineTo(x + 1.4 + i, y - 29 + math.sin(time * 5 - i * 0.5) * 1.2 * (i / 14));
    }
    for (var i = 14; i >= 0; i--) {
      cloth.lineTo(x + 1.4 + i, y - 20 + math.sin(time * 5 - i * 0.5) * 1.2 * (i / 14));
    }
    cloth.close();
    c.drawPath(cloth, _p..color = const Color(0xFFC9303C));
  }

  void _gravityZone(Canvas c, (double, double, double, double) z, double time) {
    final (x, y, w, h) = z;
    _p.shader = ui.Gradient.linear(
      Offset(x, 0),
      Offset(x + w, 0),
      [const Color(0x0086E8FF), const Color(0x2286E8FF), const Color(0x0086E8FF)],
      [0, 0.5, 1],
    );
    c.drawRect(Rect.fromLTWH(x, y, w, h), _p);
    _p.shader = null;
    for (var i = 0; i < 14; i++) {
      final px = x + (i * 7.3) % w;
      final py = y + h - ((i * 23.0 + time * 22) % h);
      c.drawCircle(Offset(px, py), 0.6, _p..color = const Color(0xCC86E8FF));
    }
  }

  // --------------------------------------------------------------- hero

  String _frame(HeroView h, double time) => switch (h.pose) {
    HeroPose.idle => 'idle${(time * 5).floor() % 4}',
    HeroPose.walk => 'walk${(time * 11).floor() % 4}',
    HeroPose.charge => h.charge < 0.25 ? 'crouch' : 'charge',
    HeroPose.jump => 'jump',
    HeroPose.apex => 'apex',
    HeroPose.fall => 'fall',
    HeroPose.fallLong => 'fallLong',
    HeroPose.land => 'land',
    HeroPose.getUp => 'getUp',
    HeroPose.victory => 'victory',
  };

  void _hero(Canvas c, HeroView h, double time) {
    final f = art.hero[_frame(h, time)] ?? art.hero['idle0']!;
    final k = _heroScale * f.scale;
    c.save();
    c.translate(h.x, h.y);
    if (h.facing < 0) c.scale(-1, 1);
    final dst = Rect.fromLTWH(-f.anchor.dx * k, -f.anchor.dy * k, f.src.width * k, f.src.height * k);
    // A thin light outline so the black silhouette reads on any backdrop.
    for (final o in const [Offset(-0.4, 0), Offset(0.4, 0), Offset(0, -0.4)]) {
      c.drawImageRect(art.heroAtlas, f.src, dst.shift(o), _outline);
    }
    c.drawImageRect(art.heroAtlas, f.src, dst, _img);
    c.restore();
    if (h.pose == HeroPose.charge && h.charge > 0) {
      final r = Rect.fromLTWH(h.x - 8, h.y - 26, 16, 2.4);
      c.drawRRect(
        RRect.fromRectAndRadius(r.inflate(0.6), const Radius.circular(1.6)),
        _p..color = const Color(0xCC0B0910),
      );
      final col = Color.lerp(const Color(0xFFFFE08A), const Color(0xFFFF4A3A), h.charge)!;
      c.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(r.left, r.top, r.width * h.charge, r.height), const Radius.circular(1.2)),
        _p..color = col,
      );
    }
  }

  /// A body from an earlier attempt, lying where it fell.
  void _corpse(Canvas c, double x, double y, int facing) {
    final f = art.hero['death'];
    if (f == null) return;
    const k = _heroScale;
    c.save();
    c.translate(x, y + 0.6);
    if (facing < 0) c.scale(-1, 1);
    // Thinner than the sheet's pose, to match his usual build.
    const kx = k * 0.85, ky = k * 0.72;
    c.drawImageRect(
      art.heroAtlas,
      f.src,
      Rect.fromLTWH(-f.anchor.dx * kx, -f.anchor.dy * ky, f.src.width * kx, f.src.height * ky),
      _dead,
    );
    c.restore();
  }

  // --------------------------------------------------------------- gore

  void _splat(Canvas c, Splat s) {
    c.drawOval(Rect.fromLTWH(s.x, s.y - 0.9, s.w, 1.8), _p..color = const Color(0xFFA0142A));
    if (s.drip > 0) {
      c.drawRect(Rect.fromLTWH(s.x + s.w / 2 - 0.4, s.y, 0.8, s.drip), _p);
      c.drawCircle(Offset(s.x + s.w / 2, s.y + s.drip), 0.7, _p);
    }
  }

  void _gib(Canvas c, Gib g) {
    final col = switch (g.kind) {
      0 => const Color(0xFF15111A), // head
      1 => const Color(0xFFE2504E), // robe
      2 => const Color(0xFFB8E04A), // a glint of the green eye
      _ => const Color(0xFFA0142A), // blood
    };
    if (g.kind == 3) {
      c.drawCircle(Offset(g.x, g.y), g.size * 0.55, _p..color = col);
    } else {
      c.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(g.x, g.y, g.size, g.size * 0.8), Radius.circular(g.size * 0.3)),
        _p..color = col,
      );
    }
  }

  // ------------------------------------------------------------- frame

  void _walls(Canvas c, SideScene s, double w, double h) {
    final l = s.roomLeft, r = s.roomLeft + SideRenderer.roomWidth;
    final top = s.camY - 4, height = h + 8;
    const dark = Color(0xF20A0810), edge = Color(0x33FFFFFF);
    if (s.wallLeft && s.camX < l) {
      c.drawRect(Rect.fromLTWH(s.camX - 2, top, l - s.camX + 2, height), _p..color = dark);
      c.drawRect(Rect.fromLTWH(l - 0.6, top, 0.6, height), _p..color = edge);
    }
    if (s.wallRight && s.camX + w > r) {
      c.drawRect(Rect.fromLTWH(r, top, s.camX + w - r + 2, height), _p..color = dark);
      c.drawRect(Rect.fromLTWH(r, top, 0.6, height), _p..color = edge);
    }
  }

  void _drawText(Canvas c, String text, double w, double y) {
    TextPainter painter(Color col) => TextPainter(
      text: TextSpan(
        text: Ui.text(text),
        style: TextStyle(fontFamily: 'Amarante', fontSize: 13, letterSpacing: 1.2, color: col, height: 1),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: w - 8);
    final tp = _text.putIfAbsent(text, () => painter(const Color(0xFFFFE29A)));
    final sh = _text.putIfAbsent('$text|s', () => painter(const Color(0xFF0B0910)));
    final x = ((w - tp.width) / 2).roundToDouble();
    sh.paint(c, Offset(x + 1, y + 1));
    tp.paint(c, Offset(x, y));
  }
}

/// The renderer the game uses: the asset-book art when it has loaded, or
/// the original pixel art (also forced with --dart-define=PIXEL_ART=true).
WorldRenderer makeWorldRenderer() {
  final art = ArtAssets.instance;
  if (usePixelArt || art == null) return SideRenderer();
  return ArtRenderer(art);
}
