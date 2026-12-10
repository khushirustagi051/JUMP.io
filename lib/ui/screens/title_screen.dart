import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../contracts/audio.dart';
import '../../game/art/art_assets.dart';
import '../live_scene.dart';
import '../style.dart';
import 'level_select_screen.dart';

/// The title screen: the finished artwork, revealed slowly from darkness.
///
/// Intro (about 7 s, tap to skip): the scene fades in through drifting fog,
/// the JUMP logo emerges with a restrained golden glow, then the subtitle,
/// then "TAP TO BEGIN" with a slow pulse. Afterwards the fog, motes, birds,
/// the hero's idle and a very slow drift keep the scene alive.
class TitleScreen extends StatefulWidget {
  const TitleScreen({super.key});

  @override
  State<TitleScreen> createState() => _TitleScreenState();
}

class _TitleScreenState extends State<TitleScreen> with SingleTickerProviderStateMixin {
  static const introEnd = 7.4;

  late final Ticker _ticker;
  final ValueNotifier<double> _time = ValueNotifier(0);

  /// Added to the clock when the intro is skipped.
  double _skip = 0;
  double _raw = 0;

  @override
  void initState() {
    super.initState();
    GameAudio.playMusic(Music.menu);
    _ticker = createTicker((d) {
      _raw = d.inMicroseconds / 1e6;
      _time.value = _raw + _skip;
    })..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  void _tap() {
    if (_time.value < introEnd) {
      // Skip to the end of the intro.
      _skip = introEnd - _raw;
      return;
    }
    GameAudio.play(Sfx.uiTap);
    Navigator.of(context).push(fadeRoute(const LevelSelectScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final art = TitleArt.instance;
    final assets = ArtAssets.instance;
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _tap,
        child: art == null
            // Fallback if the artwork failed to load.
            ? Stack(
                fit: StackFit.expand,
                children: [
                  const LiveScene(build: MenuScenes.title),
                  const Center(
                    child: PxText('JUMP', 60, color: Ui.gold, align: TextAlign.center),
                  ),
                ],
              )
            : CustomPaint(size: Size.infinite, painter: _TitlePainter(art, assets, _time)),
      ),
    );
  }
}

class _TitlePainter extends CustomPainter {
  _TitlePainter(this.art, this.assets, this.time) : super(repaint: time);

  final TitleArt art;
  final ArtAssets? assets;
  final ValueNotifier<double> time;

  static ui.Image? _glow;
  static final _img = Paint()..filterQuality = FilterQuality.medium;
  static final _p = Paint();

  /// 0..1 progress of [t] through [a]..[b], eased.
  static double _ease(double t, double a, double b) {
    final x = ((t - a) / (b - a)).clamp(0.0, 1.0);
    return x * x * (3 - 2 * x);
  }

  static ui.Image? _back;
  static Size? _backSize;

  /// The artwork stretched to cover the screen, blurred and darkened (made
  /// once per screen size), behind the artwork itself.
  ui.Image _backdrop(Size size) {
    if (_back != null && _backSize == size) return _back!;
    _back?.dispose();
    final w = art.size.width, h = art.size.height;
    final cover = math.max(size.width / w, size.height / h) * 1.1;
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    c.translate(size.width / 2, size.height / 2);
    c.scale(cover);
    c.translate(-w / 2, -h / 2);
    c.drawImage(
      art.plate,
      Offset.zero,
      Paint()
        ..imageFilter = ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14)
        ..colorFilter = const ColorFilter.matrix(<double>[
          0.5,
          0,
          0,
          0,
          0,
          0,
          0.5,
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
    );
    final pic = rec.endRecording();
    _back = pic.toImageSync(size.width.ceil(), size.height.ceil());
    _backSize = size;
    pic.dispose();
    return _back!;
  }

  /// A soft golden copy of the logo for its glow, made once.
  static ui.Image _logoGlow(ui.Image logo) {
    if (_glow != null) return _glow!;
    const pad = 60.0;
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    c.drawImage(
      logo,
      const Offset(pad, pad),
      Paint()
        ..colorFilter = const ColorFilter.mode(Color(0xFFFFC870), BlendMode.srcIn)
        ..imageFilter = ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
    );
    final pic = rec.endRecording();
    _glow = pic.toImageSync((logo.width + pad * 2).round(), (logo.height + pad * 2).round());
    pic.dispose();
    return _glow!;
  }

  void _layer(Canvas c, String name, double opacity) {
    final l = art.layers[name];
    if (l == null || opacity <= 0) return;
    final (img, at) = l;
    c.drawImage(img, at, Paint()..color = Color.fromRGBO(255, 255, 255, opacity));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final w = art.size.width, h = art.size.height;

    final scene = _ease(t, 0.2, 2.8);
    canvas.drawRect(Offset.zero & size, _p..color = Colors.black);
    // Phones are wider than the artwork: the whole artwork is shown, and the
    // sides are filled with a blurred, darkened extension of it.
    canvas.drawImage(_backdrop(size), Offset.zero, _img..color = Color.fromRGBO(255, 255, 255, scene));

    // The artwork, with a very slow drift for a sense of depth.
    final fit = math.min(size.width / w, size.height / h) * (1.02 + 0.008 * math.sin(t * 0.06));
    final dx = math.sin(t * 0.045) * 6, dy = math.cos(t * 0.05) * 3;
    canvas.save();
    canvas.translate(size.width / 2 + dx, size.height / 2 + dy);
    canvas.scale(fit);
    canvas.translate(-w / 2, -h / 2);
    canvas.drawImage(art.plate, Offset.zero, _img..color = Color.fromRGBO(255, 255, 255, scene));

    _fog(canvas, w, h, t, density: 0.55 - 0.35 * _ease(t, 0.5, 5.5));
    _birds(canvas, w, h, t, scene);
    _hero(canvas, t, scene);

    // Logo: revealed by light, a glow that swells and then settles.
    final logoIn = _ease(t, 2.4, 5.6);
    final logo = art.layers['logo'];
    if (logo != null && logoIn > 0) {
      final (img, at) = logo;
      final glow = _logoGlow(img);
      final swell = math.exp(-math.pow((t - 4.6) / 1.1, 2)) * 0.6;
      final breathe = t > _TitleScreenState.introEnd ? 0.05 * math.sin((t - _TitleScreenState.introEnd) * 0.9) : 0.0;
      final g = (logoIn * 0.28 + swell + breathe).clamp(0.0, 1.0);
      canvas.drawImage(glow, at - const Offset(60, 60), Paint()..color = Color.fromRGBO(255, 255, 255, g));
      _layer(canvas, 'logo', logoIn);
    }
    _layer(canvas, 'sub', _ease(t, 4.8, 6.4));
    // "TAP TO BEGIN": last, then a slow, gentle pulse.
    final tapIn = _ease(t, 6.6, 7.4);
    final pulse = 0.55 + 0.45 * (0.5 + 0.5 * math.cos((t - 7.4) * 2 * math.pi / 2.8));
    _layer(canvas, 'tap', tapIn * (t > 7.4 ? pulse : 1));

    _motes(canvas, w, h, t, scene);
    // Soften the artwork's left and right edges into the blurred fill.
    for (final left in [true, false]) {
      final edge = Rect.fromLTWH(left ? 0 : w - 90, 0, 90, h);
      _p.shader = ui.Gradient.linear(
        left ? edge.centerLeft : edge.centerRight,
        left ? edge.centerRight : edge.centerLeft,
        const [Color(0xCC000000), Color(0x00000000)],
      );
      canvas.drawRect(edge.inflate(1), _p);
    }
    _p.shader = null;
    canvas.restore();

    // A soft vignette over everything.
    final r = Offset.zero & size;
    _p.shader = ui.Gradient.radial(
      r.center,
      size.longestSide * 0.62,
      [const Color(0x00000000), const Color(0x00000000), const Color(0x8C000000)],
      [0, 0.55, 1],
    );
    canvas.drawRect(r, _p);
    _p.shader = null;
  }

  /// Layers of drifting fog, heavier at the start of the intro.
  void _fog(Canvas c, double w, double h, double t, {required double density}) {
    for (var layer = 0; layer < 3; layer++) {
      final speed = 6.0 + layer * 5;
      final y = h * (0.35 + layer * 0.2);
      for (var i = 0; i < 4; i++) {
        final x = ((i * w / 3 + t * speed) % (w * 1.4)) - w * 0.2;
        final rad = w * (0.22 + 0.05 * layer);
        final a = density * (0.32 - layer * 0.07);
        _p.shader = ui.Gradient.radial(Offset(x, y + math.sin(t * 0.2 + i) * 20), rad, [
          Color.fromRGBO(170, 196, 204, a),
          const Color(0x00AAC4CC),
        ]);
        c.drawCircle(Offset(x, y), rad, _p);
      }
    }
    _p.shader = null;
  }

  /// Warm dust motes drifting slowly upward.
  void _motes(Canvas c, double w, double h, double t, double opacity) {
    final rnd = math.Random(5);
    for (var i = 0; i < 40; i++) {
      final bx = rnd.nextDouble() * w, by = rnd.nextDouble() * h, sp = 6 + rnd.nextDouble() * 14;
      final x = bx + math.sin(t * 0.4 + i) * 18;
      final y = (by - t * sp) % h;
      final tw = 0.5 + 0.5 * math.sin(t * 1.3 + i * 2.1);
      c.drawCircle(
        Offset(x, y),
        1.4 + rnd.nextDouble() * 1.6,
        _p..color = Color.fromRGBO(255, 214, 150, 0.35 * tw * opacity),
      );
    }
  }

  /// A few distant birds crossing the sky now and then.
  void _birds(Canvas c, double w, double h, double t, double opacity) {
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..color = Color.fromRGBO(20, 26, 32, 0.75 * opacity);
    for (var i = 0; i < 3; i++) {
      final period = 38.0 + i * 9;
      final p = ((t + i * 13) % period) / period;
      final x = -60 + p * (w + 120);
      final y = h * (0.12 + i * 0.05) + math.sin(t * 0.7 + i) * 10;
      final flap = math.sin(t * (6 + i)) * 4;
      final s = 7.0 - i;
      c.drawPath(
        Path()
          ..moveTo(x - s, y - flap)
          ..quadraticBezierTo(x - s / 2, y - 2, x, y)
          ..quadraticBezierTo(x + s / 2, y - 2, x + s, y - flap),
        stroke,
      );
    }
  }

  /// The hero, idling where he stands in the artwork.
  void _hero(Canvas c, double t, double opacity) {
    final a = assets;
    if (a == null) return;
    final f = a.hero['idle${(t * 4).floor() % 4}'];
    if (f == null) return;
    final k = art.heroHeight / (f.src.height * f.scale) * f.scale;
    c.drawImageRect(
      a.heroAtlas,
      f.src,
      Rect.fromLTWH(
        art.heroFoot.dx - f.anchor.dx * k,
        art.heroFoot.dy - f.anchor.dy * k,
        f.src.width * k,
        f.src.height * k,
      ),
      Paint()
        ..filterQuality = FilterQuality.medium
        ..color = Color.fromRGBO(255, 255, 255, opacity),
    );
  }

  @override
  bool shouldRepaint(covariant _TitlePainter old) => false;
}

/// A short fade between screens.
Route<T> fadeRoute<T>(Widget page) => PageRouteBuilder<T>(
  transitionDuration: const Duration(milliseconds: 320),
  reverseTransitionDuration: const Duration(milliseconds: 220),
  pageBuilder: (_, _, _) => page,
  transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
);
