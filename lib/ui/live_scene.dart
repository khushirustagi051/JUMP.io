import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../contracts/game_contract.dart';
import '../game/side/biome.dart';
import '../game/side/scene.dart';
import '../game/side/side_renderer.dart';

/// An animated pixel-art room drawn behind menus.
class LiveScene extends StatefulWidget {
  const LiveScene({super.key, required this.build});

  /// Builds the scene for a moment in time (seconds).
  final SideScene Function(double time, int viewHeight) build;

  @override
  State<LiveScene> createState() => _LiveSceneState();
}

class _LiveSceneState extends State<LiveScene> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final SideRenderer _renderer = SideRenderer();
  final ValueNotifier<double> _time = ValueNotifier(0);

  @override
  void initState() {
    super.initState();
    // 30 fps is plenty for a backdrop.
    _ticker = createTicker((d) {
      final t = d.inMilliseconds / 1000;
      if (t - _time.value >= 1 / 30) _time.value = t;
    })
      ..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _renderer.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.infinite,
        painter: _Painter(_renderer, _time, widget.build),
      );
}

class _Painter extends CustomPainter {
  _Painter(this.renderer, this.time, this.scene) : super(repaint: time);
  final SideRenderer renderer;
  final ValueNotifier<double> time;
  final SideScene Function(double, int) scene;

  @override
  void paint(Canvas canvas, Size size) => renderer.render(canvas, size, scene(time.value, SideRenderer.heightFor(size)));

  @override
  bool shouldRepaint(covariant _Painter old) => false;
}

/// Backdrop scenes for the menus. Bottom-anchored so the ground sits at the
/// bottom of any screen.
abstract final class MenuScenes {
  static final _titlePlats = [Plat(-4, 318, 112, 90, seed: 51), Plat(128, 362, 60, 50, seed: 52)];
  static final _ruinsPlats = [
    Plat(-4, 344, 188, 96, seed: 11),
    Plat(12, 308, 42, 12, seed: 12),
    Plat(96, 268, 40, 10, trap: TileCode.betrayal, seed: 13),
    Plat(22, 214, 52, 12, seed: 14),
    Plat(108, 160, 48, 12, seed: 15),
  ];
  static final _spin = Plat(36, 108, 38, 5, trap: TileCode.spinCycle, seed: 16);

  static SideScene title(double t, int h) {
    return SideScene(
      biome: Biome.meadow,
      seed: 5,
      time: t,
      camY: 390.0 - h,
      plats: _titlePlats,
      decor: const [
        Decor(DecorKind.sign, 18, 318),
        Decor(DecorKind.flowers, 44, 318, seed: 4),
        Decor(DecorKind.flowers, 70, 318, seed: 5),
        Decor(DecorKind.bush, 96, 318),
      ],
      hero: HeroView(86, 318),
    );
  }

  static SideScene ruins(double t, int h) {
    _spin.spin = 0.32 + t * 0.4;
    return SideScene(
      biome: Biome.ruins,
      seed: 7,
      time: t,
      camY: 390.0 - h,
      plats: [..._ruinsPlats, _spin],
      decor: const [
        Decor(DecorKind.lantern, 22, 308),
        Decor(DecorKind.banner, 52, 226),
        Decor(DecorKind.lantern, 148, 160),
        Decor(DecorKind.skull, 150, 344),
        Decor(DecorKind.grave, 30, 344),
      ],
    );
  }
}
