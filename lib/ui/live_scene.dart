import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../contracts/game_contract.dart';
import '../game/side/biome.dart';
import '../game/side/scene.dart';
import '../game/render/world_renderer.dart';
import '../game/side/side_renderer.dart';
import '../game/smooth/smooth_renderer.dart';

/// An animated pixel-art room drawn behind menus.
class LiveScene extends StatefulWidget {
  const LiveScene({super.key, required this.build});

  /// Builds the scene for a moment in time (seconds) and a low-res view size.
  final SideScene Function(double time, int w, int h) build;

  @override
  State<LiveScene> createState() => _LiveSceneState();
}

class _LiveSceneState extends State<LiveScene> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final WorldRenderer _renderer = usePixelArt ? SideRenderer() : SmoothRenderer();
  final ValueNotifier<double> _time = ValueNotifier(0);

  @override
  void initState() {
    super.initState();
    // 30 fps is plenty for a backdrop.
    _ticker = createTicker((d) {
      final t = d.inMilliseconds / 1000;
      if (t - _time.value >= 1 / 30) _time.value = t;
    })..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _renderer.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.infinite, painter: _Painter(_renderer, _time, widget.build));
}

class _Painter extends CustomPainter {
  _Painter(this.renderer, this.time, this.scene) : super(repaint: time);
  final WorldRenderer renderer;
  final ValueNotifier<double> time;
  final SideScene Function(double, int, int) scene;

  @override
  void paint(Canvas canvas, Size size) {
    final (w, h) = SideRenderer.viewFor(size);
    renderer.render(canvas, size, scene(time.value, w, h));
  }

  @override
  bool shouldRepaint(covariant _Painter old) => false;
}

/// Backdrop scenes for the menus, laid out for the view size.
abstract final class MenuScenes {
  static final Map<String, List<Plat>> _plats = {};
  static final Map<String, List<Decor>> _decor = {};

  static SideScene title(double t, int w, int h) {
    final key = 'title|$w|$h';
    final g = h - 26.0;
    final plats = _plats.putIfAbsent(
      key,
      () => [
        Plat(-4, g, w + 8.0, 40, seed: 51),
        Plat((w * 0.08).roundToDouble(), g - 52, 46, 10, seed: 52),
        Plat((w * 0.78).roundToDouble(), g - 70, 52, 10, seed: 53),
        Plat((w * 0.62).roundToDouble(), g - 128, 38, 10, seed: 54),
      ],
    );
    final decor = _decor.putIfAbsent(
      key,
      () => [
        Decor(DecorKind.sign, w * 0.2, g),
        Decor(DecorKind.flowers, w * 0.3, g, seed: 4),
        Decor(DecorKind.flowers, w * 0.7, g, seed: 5),
        Decor(DecorKind.bush, w * 0.86, g),
        Decor(DecorKind.mushroom, w * 0.08 + 30, g - 52),
      ],
    );
    return SideScene(biome: Biome.meadow, seed: 5, time: t, plats: plats, decor: decor, hero: HeroView(w * 0.42, g));
  }

  static final _spin = Plat(0, 0, 38, 5, trap: TileCode.spinCycle, seed: 16);

  static SideScene ruins(double t, int w, int h) {
    final key = 'ruins|$w|$h';
    final g = h - 24.0;
    final plats = _plats.putIfAbsent(
      key,
      () => [
        Plat(-4, g, w + 8.0, 40, seed: 11),
        Plat((w * 0.06).roundToDouble(), g - 40, 48, 12, seed: 12),
        Plat((w * 0.32).roundToDouble(), g - 78, 40, 10, trap: TileCode.betrayal, seed: 13),
        Plat((w * 0.7).roundToDouble(), g - 56, 52, 12, seed: 14),
        Plat((w * 0.84).roundToDouble(), g - 118, 48, 12, seed: 15),
      ],
    );
    _spin
      ..x = (w * 0.52).roundToDouble()
      ..y = g - 130
      ..spin = 0.32 + t * 0.4;
    final decor = _decor.putIfAbsent(
      key,
      () => [
        Decor(DecorKind.lantern, w * 0.06 + 10, g - 40),
        Decor(DecorKind.lantern, w * 0.84 + 38, g - 118),
        Decor(DecorKind.skull, w * 0.5, g),
        Decor(DecorKind.grave, w * 0.2, g),
        Decor(DecorKind.grave, w * 0.9, g),
      ],
    );
    return SideScene(biome: Biome.ruins, seed: 7, time: t, plats: [...plats, _spin], decor: decor);
  }
}
