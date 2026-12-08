// Renders preview screenshots of JUMP into docs/screenshots/.
//
//   flutter test test/screenshots --dart-define=SCREENSHOTS=true
//
// The worlds use the real side-view pixel renderer. HUD, overlays and menus
// are design mock-ups for the app shell (Person B builds the real ones).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jump/content/tile_info.dart';
import 'package:jump/contracts/game_contract.dart';
import 'package:jump/game/side/biome.dart';
import 'package:jump/game/side/scene.dart';
import 'package:jump/game/side/side_renderer.dart';

const _enabled = bool.fromEnvironment('SCREENSHOTS');
const _outDir = 'docs/screenshots';

const _ink = Color(0xFF0B0910);
const _white = Color(0xFFF4F0EA);
const _dim = Color(0xFFA89CC0);
const _gold = Color(0xFFFFD27A);
const _blood = Color(0xFFE0303E);
const _violet = Color(0xFF8A6AF0);

class _WorldPainter extends CustomPainter {
  _WorldPainter(this.scene);
  final SideScene scene;
  final SideRenderer renderer = SideRenderer();

  @override
  void paint(Canvas canvas, Size size) => renderer.render(canvas, size, scene);

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

Widget _world(SideScene s) => CustomPaint(painter: _WorldPainter(s), size: Size.infinite);

Text _t(String s, double size, {Color color = _white, TextAlign align = TextAlign.left, double height = 1.45}) => Text(
      s,
      textAlign: align,
      style: TextStyle(
        fontFamily: 'PressStart2P',
        fontSize: size,
        color: color,
        height: height,
        shadows: const [Shadow(color: _ink, offset: Offset(2, 2))],
      ),
    );

/// 7x7 pixel skull icon.
class _Skull extends CustomPainter {
  const _Skull();
  static const rows = ['.xxxxx.', 'xxxxxxx', 'x..x..x', 'x..x..x', 'xxx.xxx', '.xxxxx.', '.x.x.x.'];
  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 7;
    final p = Paint()..color = _white;
    final s = Paint()..color = _ink;
    for (var j = 0; j < 7; j++) {
      for (var i = 0; i < 7; i++) {
        if (rows[j][i] == 'x') {
          canvas.drawRect(Rect.fromLTWH(i * cell + 2, j * cell + 2, cell, cell), s);
        }
      }
    }
    for (var j = 0; j < 7; j++) {
      for (var i = 0; i < 7; i++) {
        if (rows[j][i] == 'x') canvas.drawRect(Rect.fromLTWH(i * cell, j * cell, cell, cell), p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

Widget _hud({required int deaths, required int height, String? zone}) => Padding(
      padding: const EdgeInsets.fromLTRB(18, 46, 18, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const SizedBox(width: 21, height: 21, child: CustomPaint(painter: _Skull())),
          const SizedBox(width: 10),
          _t('$deaths', 14),
          const Spacer(),
          _t('$height M', 14, color: _gold),
          const Spacer(),
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(border: Border.all(color: _white, width: 2), color: const Color(0x66000000)),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Container(width: 4, height: 12, color: _white),
              const SizedBox(width: 5),
              Container(width: 4, height: 12, color: _white),
            ]),
          ),
        ]),
        if (zone != null) ...[const SizedBox(height: 14), _t(zone, 8, color: _dim, align: TextAlign.center)],
      ]),
    );

Widget _controls({bool jumpHeld = false}) {
  Widget pad(String label, {double size = 50, bool held = false}) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: held ? const Color(0x55FFD27A) : const Color(0x44000000),
          border: Border.all(color: held ? _gold : const Color(0xAAF4F0EA), width: 3),
        ),
        child: Center(child: _t(label, held ? 12 : 16, color: held ? _gold : _white)),
      );
  return Positioned(
    left: 18,
    right: 18,
    bottom: 20,
    child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      pad('<'),
      const SizedBox(width: 10),
      pad('>'),
      const Spacer(),
      pad(jumpHeld ? 'HOLD' : 'JUMP', size: 66, held: jumpHeld),
    ]),
  );
}

Future<void> _shoot(WidgetTester tester, String name, Widget screen, {double width = 360}) async {
  final key = GlobalKey();
  await tester.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Align(
      alignment: Alignment.topLeft,
      child: RepaintBoundary(
        key: key,
        child: SizedBox(width: width, height: 780, child: Material(color: _ink, child: screen)),
      ),
    ),
  ));
  await tester.pump();
  final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_outDir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

// ----------------------------------------------------------------- rooms

SideScene meadowRoom({HeroView? hero, double time = 1.3, bool crumble = true}) {
  final c = Plat(104, 262, 40, 10, trap: TileCode.fakeConfidence, seed: 3)..crumble = crumble ? 0.5 : 0;
  return SideScene(
    biome: Biome.meadow,
    seed: 3,
    time: time,
    plats: [
      Plat(-4, 336, 188, 40, seed: 1),
      Plat(16, 300, 44, 10, seed: 2),
      c,
      Plat(30, 205, 38, 10, seed: 4),
      Plat(116, 150, 48, 12, seed: 5),
      Plat(52, 94, 30, 9, seed: 6),
    ],
    decor: const [
      Decor(DecorKind.flowers, 26, 336, seed: 1),
      Decor(DecorKind.flowers, 150, 336, seed: 2),
      Decor(DecorKind.mushroom, 164, 336),
      Decor(DecorKind.bush, 26, 300),
      Decor(DecorKind.flowers, 44, 205, seed: 3),
      Decor(DecorKind.sign, 138, 150),
      Decor(DecorKind.mushroom, 70, 94),
    ],
    hero: hero ?? HeroView(66, 336, pose: HeroPose.charge, charge: 0.7),
  );
}

SideScene ruinsRoom({double time = 2.1}) {
  final b = Plat(96, 268, 40, 10, trap: TileCode.betrayal, seed: 13)..slide = 16;
  final spin = Plat(36, 108, 38, 5, trap: TileCode.spinCycle, seed: 16)..spin = 0.32;
  return SideScene(
    biome: Biome.ruins,
    seed: 7,
    time: time,
    plats: [
      Plat(-4, 344, 188, 46, seed: 11),
      Plat(12, 308, 42, 12, seed: 12),
      b,
      Plat(22, 214, 52, 12, seed: 14),
      Plat(108, 160, 48, 12, seed: 15),
      spin,
    ],
    decor: const [
      Decor(DecorKind.lantern, 22, 308),
      Decor(DecorKind.banner, 52, 226),
      Decor(DecorKind.lantern, 148, 160),
      Decor(DecorKind.skull, 150, 344),
      Decor(DecorKind.grave, 30, 344),
    ],
    hero: HeroView(98, 284, pose: HeroPose.jump),
  );
}

SideScene depthsRoom({double time = 3.4}) {
  final half = Plat(98, 132, 42, 10, trap: TileCode.halfGone, seed: 25)..crumble = 0.45;
  return SideScene(
    biome: Biome.depths,
    seed: 11,
    time: time,
    plats: [
      Plat(-4, 348, 188, 42, seed: 21),
      Plat(14, 316, 36, 10, seed: 22),
      Plat(72, 282, 30, 8, trap: TileCode.invisible, seed: 23)
        ..hidden = true
        ..found = true,
      Plat(118, 240, 46, 12, seed: 24),
      Plat(6, 196, 42, 10, seed: 26),
      half,
      Plat(58, 66, 32, 9, seed: 27),
    ],
    gravityZones: const [(10, 84, 34, 112)],
    decor: const [
      Decor(DecorKind.crystal, 150, 240),
      Decor(DecorKind.grave, 34, 348),
      Decor(DecorKind.crystal, 160, 348, seed: 2),
      Decor(DecorKind.skull, 120, 348),
    ],
    hero: HeroView(130, 214, pose: HeroPose.fall, facing: -1),
  );
}

SideScene deathRoom() {
  final spikes = Plat(58, 318, 64, 12, trap: TileCode.delayedTroll, seed: 33)
    ..spikes = 1
    ..bloody = true;
  return SideScene(
    biome: Biome.ruins,
    seed: 21,
    time: 0.6,
    plats: [
      Plat(-4, 366, 188, 24, seed: 31),
      Plat(8, 270, 40, 12, seed: 32),
      spikes,
      Plat(132, 250, 44, 12, seed: 34),
      Plat(60, 170, 52, 12, seed: 35),
    ],
    decor: const [
      Decor(DecorKind.skull, 52, 366),
      Decor(DecorKind.skull, 130, 366, seed: 3),
      Decor(DecorKind.lantern, 150, 250),
      Decor(DecorKind.banner, 86, 182),
    ],
    splats: const [
      Splat(60, 317, 12, drip: 4),
      Splat(76, 317, 18, drip: 8),
      Splat(98, 317, 14, drip: 5),
      Splat(114, 317, 8),
      Splat(66, 330, 8, drip: 12),
      Splat(88, 330, 7, drip: 22),
      Splat(104, 330, 6, drip: 16),
      Splat(80, 365, 16),
      Splat(100, 365, 10),
      Splat(10, 269, 12, drip: 6),
      Splat(138, 249, 9, drip: 3),
    ],
    gibs: const [
      // Torn cloak, scarf and mask pieces.
      Gib(82, 296, 5, 0),
      Gib(100, 286, 4, 0),
      Gib(66, 300, 4, 0),
      Gib(112, 302, 3, 0),
      Gib(91, 276, 4, 1),
      Gib(74, 284, 3, 1),
      Gib(106, 270, 3, 1),
      Gib(88, 304, 5, 2),
      Gib(118, 288, 3, 2),
      // Blood spray.
      Gib(78, 270, 2, 3),
      Gib(96, 262, 2, 3),
      Gib(62, 282, 2, 3),
      Gib(120, 274, 2, 3),
      Gib(86, 252, 1, 3),
      Gib(72, 258, 1, 3),
      Gib(110, 256, 1, 3),
      Gib(54, 296, 2, 3),
      Gib(128, 292, 2, 3),
      Gib(94, 296, 2, 3),
      Gib(102, 310, 2, 3),
      Gib(70, 312, 2, 3),
    ],
  );
}

SideScene fakeFinishRoom() {
  final floor = Plat(54, 262, 72, 12, trap: TileCode.fakeConfidence, seed: 43)..crumble = 0.4;
  return SideScene(
    biome: Biome.ruins,
    seed: 31,
    time: 4.2,
    banner: 'LEVEL COMPLETE!',
    plats: [
      Plat(-4, 370, 188, 20, seed: 41),
      Plat(10, 320, 34, 10, seed: 42),
      floor,
      Plat(136, 196, 38, 10, seed: 44),
    ],
    decor: const [Decor(DecorKind.skull, 30, 370), Decor(DecorKind.lantern, 156, 196)],
    fakeFinish: (86, 262),
    hero: HeroView(74, 274, pose: HeroPose.fall),
  );
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final loader = FontLoader('PressStart2P')..addFont(rootBundle.load('assets/fonts/PressStart2P-Regular.ttf'));
    await loader.load();
  });

  testWidgets('screenshots', skip: !_enabled, (tester) async {
    tester.view.physicalSize = const Size(2160, 1560);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    // 0. The three biomes side by side.
    Widget panel(SideScene s, String n, String name) => SizedBox(
          width: 360,
          child: Stack(fit: StackFit.expand, children: [
            _world(s),
            Positioned(
              left: 0,
              right: 0,
              bottom: 34,
              child: Column(children: [
                _t(n, 9, color: _dim, align: TextAlign.center),
                const SizedBox(height: 8),
                _t(name, 12, align: TextAlign.center),
              ]),
            ),
          ]),
        );
    await _shoot(
      tester,
      '00_biomes',
      Row(children: [
        panel(meadowRoom(hero: HeroView(66, 336)), 'LEVELS 1-2', 'SUNSET MEADOW'),
        panel(ruinsRoom(), 'LEVELS 3-4', 'FALLEN KINGDOM'),
        panel(depthsRoom(), 'LEVEL 5', 'HOLLOW DEPTHS'),
      ]),
      width: 1080,
    );

    // 1. Title.
    final title = SideScene(
      biome: Biome.meadow,
      seed: 5,
      time: 0.4,
      plats: [Plat(-4, 318, 112, 70, seed: 51), Plat(128, 362, 60, 30, seed: 52)],
      decor: const [
        Decor(DecorKind.sign, 18, 318),
        Decor(DecorKind.flowers, 44, 318, seed: 4),
        Decor(DecorKind.flowers, 70, 318, seed: 5),
        Decor(DecorKind.bush, 96, 318),
      ],
      hero: HeroView(86, 318),
    );
    await _shoot(
      tester,
      '01_title',
      Stack(fit: StackFit.expand, children: [
        _world(title),
        Column(children: [
          const SizedBox(height: 104),
          _t('JUMP', 66, color: _gold, align: TextAlign.center, height: 1),
          const SizedBox(height: 16),
          _t('JUST UNO MORE JUMP', 11, align: TextAlign.center),
          const Spacer(),
          _t('TAP TO BEGIN', 14, align: TextAlign.center),
          const SizedBox(height: 22),
          _t('APP-O-THON 2026', 8, color: _dim, align: TextAlign.center),
          const SizedBox(height: 38),
        ]),
      ]),
    );

    // 2. Meadow gameplay: charging a jump, Fake Confidence crumbling.
    await _shoot(
      tester,
      '02_meadow_charge',
      Stack(fit: StackFit.expand, children: [
        _world(meadowRoom()),
        _hud(deaths: 7, height: 12, zone: 'SUNSET MEADOW'),
        _controls(jumpHeld: true),
      ]),
    );

    // 3. Ruins: The Betrayal slides away mid-jump.
    await _shoot(
      tester,
      '03_ruins_betrayal',
      Stack(fit: StackFit.expand, children: [
        _world(ruinsRoom()),
        _hud(deaths: 31, height: 58, zone: 'FALLEN KINGDOM'),
        _controls(),
      ]),
    );

    // 4. Depths: invisible platform, gravity column, Half Gone.
    await _shoot(
      tester,
      '04_depths',
      Stack(fit: StackFit.expand, children: [
        _world(depthsRoom()),
        _hud(deaths: 112, height: 141, zone: 'HOLLOW DEPTHS'),
        _controls(),
      ]),
    );

    // 5. Brutal death on Delayed Troll spikes.
    await _shoot(
      tester,
      '05_death',
      Stack(fit: StackFit.expand, children: [
        _world(deathRoom()),
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xDD07060F), Color(0x8807060F), Color(0x0007060F)],
              stops: [0.0, 0.36, 0.55],
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 120,
          child: Column(children: [
            _t('SPLAT.', 34, color: _blood, align: TextAlign.center, height: 1),
            const SizedBox(height: 26),
            _t('IT WAS WAITING\nFOR YOU.', 12, align: TextAlign.center, height: 1.7),
            const SizedBox(height: 22),
            _t('FELL 2 SCREENS  ·  DEATH #23', 8, color: _dim, align: TextAlign.center),
          ]),
        ),
        Positioned(left: 0, right: 0, bottom: 70, child: _t('TAP TO TRY AGAIN', 12, color: _gold, align: TextAlign.center)),
      ]),
    );

    // 6. Fake Finish.
    await _shoot(
      tester,
      '06_fake_finish',
      Stack(fit: StackFit.expand, children: [
        _world(fakeFinishRoom()),
        _hud(deaths: 46, height: 96, zone: 'FALLEN KINGDOM'),
      ]),
    );

    // 7. Pattern Journal over a dimmed Depths backdrop.
    Widget slot(TileCode code, bool known) {
      final info = tileInfo[code]!;
      final col = Color(info.color);
      return Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: known ? col : const Color(0x88000000),
          border: Border.all(color: known ? _white : const Color(0xFF4A3F6E), width: 3),
        ),
        child: Center(
          child: Text(known ? info.symbol : '?',
              style: TextStyle(
                  fontFamily: 'PressStart2P',
                  fontSize: 13,
                  color: known ? (col.computeLuminance() > 0.45 ? _ink : _white) : const Color(0xFF6E5EA0))),
        ),
      );
    }

    Widget row(String name, List<TileCode> seq, int known) => Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _t(name, 9, color: _dim),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [for (var i = 0; i < seq.length; i++) slot(seq[i], i < known)]),
          ]),
        );
    const s = TileCode.safe, c = TileCode.fakeConfidence, b = TileCode.betrayal, h = TileCode.halfGone;
    const r = TileCode.spinCycle, inv = TileCode.invisible;
    await _shoot(
      tester,
      '07_pattern_journal',
      Stack(fit: StackFit.expand, children: [
        _world(depthsRoom()),
        Container(color: const Color(0xCC07060F)),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 56, 22, 22),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _t('PATTERN', 20, color: _gold),
            _t('JOURNAL', 20, color: _gold),
            const SizedBox(height: 14),
            _t('< FALLEN KINGDOM >', 9),
            const SizedBox(height: 24),
            row('THE CLIMB', [s, s, b, s, c, s], 6),
            row('THE ARCHES', [s, r, s, h, s], 3),
            row('THE THRONE', [s, inv, b, s, c, h, s, r], 0),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: const Color(0x99000000), border: Border.all(color: _violet, width: 2)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                slot(b, true),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _t('THE BETRAYAL', 10, color: _gold),
                    const SizedBox(height: 8),
                    _t(tileInfo[b]!.description, 8, height: 1.7),
                  ]),
                ),
              ]),
            ),
            const Spacer(),
            _t('9 OF 19 SECRETS FOUND', 9, color: _dim, align: TextAlign.center),
          ]),
        ),
      ]),
    );

    // 8. Level select: the climb from sunset to darkness.
    Widget card(String n, String name, String biome, Color accent, {int stars = 0, String? best, bool locked = false}) =>
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: locked ? const Color(0xAA07060F) : const Color(0xBB0B0910),
            border: Border.all(color: locked ? const Color(0xFF3A3256) : accent, width: 2),
          ),
          child: Row(children: [
            _t(n, 18, color: locked ? const Color(0xFF3A3256) : accent),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _t(locked ? '? ? ?' : name, 9, color: locked ? const Color(0xFF4A3F6E) : _white),
                const SizedBox(height: 7),
                _t(locked ? biome : (best ?? biome), 7, color: locked ? const Color(0xFF4A3F6E) : _dim),
              ]),
            ),
            if (!locked)
              Row(children: [
                for (var i = 0; i < 3; i++)
                  Container(margin: const EdgeInsets.only(left: 3), width: 10, height: 10, color: i < stars ? _gold : const Color(0xFF3A3256)),
              ]),
          ]),
        );
    await _shoot(
      tester,
      '08_level_select',
      Stack(fit: StackFit.expand, children: [
        _world(ruinsRoom()),
        Container(color: const Color(0x99000000)),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 56, 20, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _t('THE CLIMB', 20, color: _gold),
            const SizedBox(height: 26),
            card('01', 'TRUST ISSUES', 'SUNSET MEADOW', const Color(0xFFFFA55C), stars: 3, best: '0:21.4  ·  2 DEATHS'),
            card('02', 'BETRAYAL BLVD', 'SUNSET MEADOW', const Color(0xFFFFA55C), stars: 2, best: '1:02.7  ·  19 DEATHS'),
            card('03', 'NOW YOU SEE ME', 'FALLEN KINGDOM', const Color(0xFFC08098), stars: 1, best: '3:40.0  ·  61 DEATHS'),
            card('04', 'SPIN DOCTOR', 'FALLEN KINGDOM', const Color(0xFFC08098), locked: true),
            card('05', 'THE LONG CON', 'HOLLOW DEPTHS', _violet, locked: true),
            const Spacer(),
            Container(
              height: 56,
              decoration: BoxDecoration(color: _gold, border: Border.all(color: _ink, width: 3)),
              child: Center(child: Text('CONTINUE', style: TextStyle(fontFamily: 'PressStart2P', fontSize: 13, color: _ink))),
            ),
          ]),
        ),
      ]),
    );
  });
}

