// Renders preview screenshots of JUMP into docs/screenshots/.
//
//   flutter test test/screenshots --dart-define=SCREENSHOTS=true
//
// The gameplay frames use the real pixel renderer and level files. The menu
// screens are design mock-ups for the app shell (Person B builds the real ones).
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jump/content/death_messages.dart';
import 'package:jump/content/tile_info.dart';
import 'package:jump/contracts/game_contract.dart';
import 'package:jump/game/level/level_data.dart';
import 'package:jump/game/render/pixel_renderer.dart';
import 'package:jump/game/tiles/tile.dart';
import 'package:jump/game/world/track.dart';

const _enabled = bool.fromEnvironment('SCREENSHOTS');
const _outDir = 'docs/screenshots';

// UI palette.
const _bg = Color(0xFF1A1C2C);
const _panel = Color(0xFF262B44);
const _line = Color(0xFF566C86);
const _accent = Color(0xFFFFCD75);
const _danger = Color(0xFFB13E53);
const _good = Color(0xFFA7F070);
const _white = Color(0xFFF4F4F4);
const _grey = Color(0xFF94B0C2);

class _Body implements Body {
  _Body(this.x, this.y, this.z);
  @override
  final double x, y, z;
  @override
  bool get sliding => false;
  @override
  bool get airborne => y.abs() > 0.01;
}

class _Scene implements RenderScene {
  _Scene(this.level, this.levelIndex, this.player,
      {this.time = 0.3, this.ghost, this.ghostAlpha = 0.45, this.bannerText})
      : track = Track(level);

  @override
  final LevelData level;
  @override
  final int levelIndex;
  @override
  final Body player;
  @override
  final double time;
  @override
  final Body? ghost;
  @override
  final double ghostAlpha;
  @override
  String? get bigText => null;
  @override
  final String? bannerText;
  final Track track;

  @override
  List<Tile> rowTiles(int row) => track.row(row);
  @override
  bool invisibleKnown(Tile tile) => true;
  @override
  double get cameraDip => 0;

  Tile tile(int row, int lane) => track.row(row)[lane];
}

class _WorldPainter extends CustomPainter {
  _WorldPainter(this.scene);
  final _Scene scene;
  final PixelRenderer renderer = PixelRenderer();

  @override
  void paint(Canvas canvas, Size size) => renderer.render(canvas, size, scene);

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

Widget _world(_Scene scene) => CustomPaint(painter: _WorldPainter(scene), size: Size.infinite);

Text _t(String s, double size, {Color color = _white, TextAlign align = TextAlign.left, double height = 1.4}) => Text(
      s,
      textAlign: align,
      style: TextStyle(
        fontFamily: 'PressStart2P',
        fontSize: size,
        color: color,
        height: height,
        shadows: const [Shadow(color: Color(0xFF000000), offset: Offset(2, 2))],
      ),
    );

Widget _panelBox({required Widget child, Color border = _white, Color fill = _panel, EdgeInsets? pad}) => Container(
      padding: pad ?? const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: fill,
        border: Border.all(color: border, width: 3),
        boxShadow: const [BoxShadow(color: Color(0xFF000000), offset: Offset(5, 5))],
      ),
      child: child,
    );

Widget _button(String label, {Color color = _accent, Color text = _bg}) => Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 18),
      decoration: BoxDecoration(
        color: color,
        border: Border.all(color: _bg, width: 3),
        boxShadow: const [BoxShadow(color: Color(0xFF000000), offset: Offset(0, 5))],
      ),
      child: Center(child: _t(label, 12, color: text).copyWithNoShadow()),
    );

extension on Text {
  Text copyWithNoShadow() => Text(data!, textAlign: textAlign, style: style!.copyWith(shadows: const []));
}

Widget _hud({required int deaths, required String time, required double progress, required List<double> marks, String? level}) {
  return Padding(
    padding: const EdgeInsets.fromLTRB(14, 44, 14, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _panelBox(
              pad: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(children: [
                Container(width: 12, height: 12, color: _danger),
                const SizedBox(width: 8),
                _t(deaths.toString().padLeft(2, '0'), 12),
              ]),
            ),
            const SizedBox(width: 10),
            _panelBox(
              pad: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: _t(time, 12, color: _accent),
            ),
            const Spacer(),
            _panelBox(
              pad: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: _t('II', 12),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 14,
          child: LayoutBuilder(builder: (context, c) {
            return Stack(children: [
              Container(decoration: BoxDecoration(color: _bg, border: Border.all(color: _white, width: 2))),
              Positioned(left: 2, top: 2, bottom: 2, width: (c.maxWidth - 4) * progress, child: Container(color: _good)),
              for (final m in marks)
                Positioned(left: (c.maxWidth - 4) * m, top: 0, bottom: 0, width: 4, child: Container(color: _accent)),
            ]);
          }),
        ),
        if (level != null) ...[
          const SizedBox(height: 10),
          _t(level, 8, color: _grey),
        ],
      ],
    ),
  );
}

Widget _controlsHint() => Positioned(
      left: 0,
      right: 0,
      bottom: 34,
      child: Center(child: _t('SWIPE  < ^ v >', 9, color: _grey)),
    );

Widget _tileIcon(TileCode code, {bool known = true, double size = 44}) {
  final info = tileInfo[code]!;
  final color = Color(info.color);
  return Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: known ? color : _bg,
      border: Border.all(color: known ? _white : _line, width: 3),
    ),
    child: Center(
      child: _t(known ? info.symbol : '?', 14,
              color: known ? (color.computeLuminance() > 0.5 ? _bg : _white) : _line)
          .copyWithNoShadow(),
    ),
  );
}

Future<LevelData> _level(String id, {Map<String, String>? extraRows}) async {
  final text = await rootBundle.loadString('assets/levels/$id.json');
  final map = jsonDecode(text) as Map<String, dynamic>;
  if (extraRows != null) (map['rows'] as Map<String, dynamic>).addAll(extraRows);
  return LevelData.fromJson(map);
}

Future<void> _shoot(WidgetTester tester, String name, Widget screen) async {
  final key = GlobalKey();
  await tester.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    home: RepaintBoundary(
      key: key,
      child: SizedBox(width: 360, height: 780, child: Material(color: _bg, child: screen)),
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

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final loader = FontLoader('PressStart2P')..addFont(rootBundle.load('assets/fonts/PressStart2P-Regular.ttf'));
    await loader.load();
  });

  testWidgets('screenshots', skip: !_enabled, (tester) async {
    tester.view.physicalSize = const Size(720, 1560);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final l0 = (await tester.runAsync(() => _level('level_00')))!;
    final l1 = (await tester.runAsync(() => _level('level_01')))!;
    final l1fake = (await tester.runAsync(() => _level('level_01', extraRows: {'150': 'F F F'})))!;

    // 1. Title screen over a live track.
    final title = _Scene(l1, 1, _Body(0, 0, 14.4), time: 0.1);
    await _shoot(
      tester,
      '01_title',
      Stack(fit: StackFit.expand, children: [
        _world(title),
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xEE1A1C2C), Color(0x001A1C2C), Color(0x001A1C2C), Color(0xCC1A1C2C)],
              stops: [0.0, 0.42, 0.7, 1.0],
            ),
          ),
        ),
        Column(children: [
          const SizedBox(height: 120),
          _t('JUMP', 64, color: _accent, align: TextAlign.center, height: 1),
          const SizedBox(height: 18),
          _t('JUST UNO MORE JUMP', 11, align: TextAlign.center),
          const Spacer(),
          _t('TAP TO JUMP', 16, align: TextAlign.center),
          const SizedBox(height: 26),
          _t('APP-O-THON 2026', 8, color: _grey, align: TextAlign.center),
          const SizedBox(height: 40),
        ]),
      ]),
    );

    // 2. Gameplay with HUD: Fake Confidence section of level 1.
    final play = _Scene(l1, 1, _Body(0, 0, 10.35), time: 0.55);
    final collapsing = play.tile(13, 1)
      ..solid = false
      ..y = -0.35
      ..shake = 1;
    collapsing.vy = -2;
    await _shoot(
      tester,
      '02_gameplay',
      Stack(fit: StackFit.expand, children: [
        _world(play),
        _hud(deaths: 7, time: '00:42.3', progress: 0.08, marks: const [55 / 160, 108 / 160], level: '01 BETRAYAL BOULEVARD'),
        _controlsHint(),
      ]),
    );

    // 3. The Betrayal mid-slide, with last attempt's ghost.
    final betray = _Scene(l0, 0, _Body(0, 0.85, 56.9), time: 0.62, ghost: _Body(1, 0, 57.6), ghostAlpha: 0.5);
    for (final r in [59, 63]) {
      final b = betray.tile(r, 1);
      b.x = r == 59 ? 0.55 : 0.0;
      b.triggered = r == 59;
    }
    await _shoot(
      tester,
      '03_betrayal_ghost',
      Stack(fit: StackFit.expand, children: [
        _world(betray),
        _hud(deaths: 3, time: '00:31.8', progress: 56.9 / 120, marks: const [50 / 120, 80 / 120], level: '00 TRUST ISSUES'),
      ]),
    );

    // 4. Death overlay after a Fake Confidence tile.
    final death = _Scene(l1, 1, _Body(0, -0.9, 13.3), time: 0.8);
    death.tile(13, 1)
      ..solid = false
      ..y = -1.6;
    await _shoot(
      tester,
      '04_death',
      Stack(fit: StackFit.expand, children: [
        _world(death),
        Container(color: const Color(0x99000000)),
        Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 26),
            child: _panelBox(
              border: _danger,
              pad: const EdgeInsets.fromLTRB(18, 24, 18, 24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                _t('YOU DIED', 22, color: _danger, align: TextAlign.center),
                const SizedBox(height: 22),
                _t(deathMessages[DeathCause.fakeConfidence]!.first.toUpperCase(), 11, align: TextAlign.center, height: 1.7),
                const SizedBox(height: 22),
                _t('DEATHS: 08', 10, color: _accent, align: TextAlign.center),
                const SizedBox(height: 28),
                _t('TAP TO RETRY', 12, align: TextAlign.center),
              ]),
            ),
          ),
        ),
      ]),
    );

    // 5. Fake Finish: the banner, the floor dropping, the real gate ahead.
    final fake = _Scene(l1fake, 1, _Body(0, 0.9, 151.2), time: 1.1, bannerText: 'LEVEL COMPLETE!');
    for (var lane = 0; lane < 3; lane++) {
      fake.tile(152, lane)
        ..solid = false
        ..y = -0.5
        ..shake = 1;
      fake.tile(153, lane)
        ..solid = false
        ..y = -0.2
        ..shake = 1;
    }
    await _shoot(
      tester,
      '05_fake_finish',
      Stack(fit: StackFit.expand, children: [
        _world(fake),
        _hud(deaths: 23, time: '02:14.9', progress: 151.2 / 160, marks: const [55 / 160, 108 / 160]),
      ]),
    );

    // 6. Pattern Journal.
    Widget patternRow(String name, List<TileCode> seq, int known) => Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _t(name, 9, color: _grey),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (var i = 0; i < seq.length; i++) _tileIcon(seq[i], known: i < known, size: 38),
            ]),
          ]),
        );
    final p = l1.patterns;
    await _shoot(
      tester,
      '06_pattern_journal',
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 52, 18, 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _t('PATTERN', 20, color: _accent),
          _t('JOURNAL', 20, color: _accent),
          const SizedBox(height: 14),
          _t('< 01 BETRAYAL BOULEVARD >', 9),
          const SizedBox(height: 18),
          _panelBox(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              patternRow('PATTERN A', p['C6']!, 6),
              patternRow('PATTERN B', p['H5']!, 3),
              patternRow('PATTERN C', p['MIX']!, 0),
            ]),
          ),
          const SizedBox(height: 18),
          _panelBox(
            border: _accent,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _tileIcon(TileCode.fakeConfidence),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _t(tileInfo[TileCode.fakeConfidence]!.name.toUpperCase(), 10, color: _accent),
                  const SizedBox(height: 8),
                  _t(tileInfo[TileCode.fakeConfidence]!.description, 8, height: 1.7),
                ]),
              ),
            ]),
          ),
          const Spacer(),
          _t('9 OF 19 SLOTS FOUND', 9, color: _grey, align: TextAlign.center),
        ]),
      ),
    );

    // 7. Level select.
    Widget card(String n, String name, int stars, String best, String deaths, {bool locked = false, bool current = false}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: _panelBox(
            border: current ? _accent : (locked ? _line : _white),
            fill: locked ? const Color(0xFF1F2236) : _panel,
            child: Row(children: [
              _t(n, 18, color: locked ? _line : _accent),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _t(locked ? '???' : name, 9, color: locked ? _line : _white),
                  const SizedBox(height: 8),
                  if (locked)
                    _t('LOCKED', 8, color: _line)
                  else
                    Row(children: [
                      for (var i = 0; i < 3; i++)
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: Container(width: 12, height: 12, color: i < stars ? _accent : _line),
                        ),
                      const SizedBox(width: 8),
                      _t('$best  x$deaths', 8, color: _grey),
                    ]),
                ]),
              ),
            ]),
          ),
        );
    await _shoot(
      tester,
      '07_level_select',
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 52, 18, 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _t('SELECT', 20, color: _accent),
          _t('LEVEL', 20, color: _accent),
          const SizedBox(height: 26),
          card('00', 'TRUST ISSUES', 3, '0:21.4', '2'),
          card('01', 'BETRAYAL BLVD', 1, '1:02.7', '19', current: true),
          card('02', 'NOW YOU SEE ME', 0, '', '', locked: true),
          card('03', 'SPIN DOCTOR', 0, '', '', locked: true),
          card('04', 'THE LONG CON', 0, '', '', locked: true),
          const Spacer(),
          _button('PLAY 01'),
        ]),
      ),
    );

    // 8. Leaderboard: Hall of Shame.
    const shame = [
      ('gravity_victim', 1204),
      ('trust_no_tile', 987),
      ('one_more_jump', 803),
      ('void_enjoyer', 655),
      ('half_gone_hank', 512),
      ('fake_finisher', 430),
      ('YOU', 211),
    ];
    await _shoot(
      tester,
      '08_hall_of_shame',
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 52, 18, 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _t('LEADER', 20, color: _accent),
          _t('BOARDS', 20, color: _accent),
          const SizedBox(height: 22),
          Row(children: [
            Expanded(child: _button('SPEEDRUN', color: _panel, text: _grey)),
            const SizedBox(width: 10),
            Expanded(child: _button('SHAME', color: _danger, text: _white)),
          ]),
          const SizedBox(height: 22),
          _panelBox(
            child: Column(children: [
              for (var i = 0; i < shame.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: Row(children: [
                    SizedBox(width: 38, child: _t(i == shame.length - 1 ? '42' : '${i + 1}', 10, color: i == 0 ? _danger : _grey)),
                    Expanded(child: _t(shame[i].$1, 9, color: shame[i].$1 == 'YOU' ? _accent : _white)),
                    _t('${shame[i].$2}', 10, color: i == 0 ? _danger : _white),
                  ]),
                ),
            ]),
          ),
          const Spacer(),
          _t('TOTAL DEATHS, ALL LEVELS', 8, color: _grey, align: TextAlign.center),
        ]),
      ),
    );
  });
}
