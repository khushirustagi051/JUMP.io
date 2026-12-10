// Drives the real app and game and saves frames to build/frames/.
//
//   flutter test test/screenshots/game_frames_test.dart --dart-define=SCREENSHOTS=true
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jump/contracts/audio.dart';
import 'package:jump/contracts/game_contract.dart';
import 'package:jump/contracts/levels.dart';
import 'package:jump/game/art/art_assets.dart';
import 'package:jump/game/jump_game.dart';
import 'package:jump/ui/screens/game_screen.dart';
import 'package:jump/ui/screens/journal_screen.dart';
import 'package:jump/ui/screens/level_select_screen.dart';
import 'package:jump/ui/screens/title_screen.dart';
import 'package:jump/ui/style.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _enabled = bool.fromEnvironment('SCREENSHOTS');
const _outDir = 'build/frames';
final _key = GlobalKey();

Future<void> _shoot(WidgetTester tester, String name) async {
  await tester.runAsync(() async {
    final boundary = _key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_outDir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

Widget _wrap(Widget child) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: ThemeData(fontFamily: 'PressStart2P'),
  home: RepaintBoundary(key: _key, child: child),
);

/// Advances the game by [seconds] in 1/60 s frames.
Future<void> _play(WidgetTester tester, double seconds) async {
  for (var i = 0; i < (seconds * 60).round(); i++) {
    await tester.pump(const Duration(microseconds: 16667));
  }
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    GameAudio.sfxVolume = 0;
    GameAudio.musicVolume = 0;
    final loader = FontLoader('PressStart2P')..addFont(rootBundle.load('assets/fonts/PressStart2P-Regular.ttf'));
    await loader.load();
    for (final (family, file) in const [
      ('Amarante', 'Amarante-Regular.ttf'),
      ('CormorantSC', 'CormorantSC-Bold.ttf'),
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load('assets/fonts/$file'))).load();
    }
  });

  testWidgets('frames', skip: !_enabled, (tester) async {
    tester.view.physicalSize = const Size(1560, 720);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.runAsync(ArtAssets.load);
    await tester.runAsync(TitleArt.load);
    await tester.runAsync(Ui.loadLettering);
    expect(ArtAssets.instance, isNotNull);

    await tester.pumpWidget(_wrap(const TitleScreen()));
    await _play(tester, 1.2);
    await _shoot(tester, '01a_title_fade');
    await _play(tester, 3.2);
    await _shoot(tester, '01b_title_logo');
    await _play(tester, 4.0);
    await _shoot(tester, '01c_title_full');

    await tester.pumpWidget(_wrap(const LevelSelectScreen()));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await _play(tester, 0.5);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
    await _play(tester, 0.2);
    await _shoot(tester, '02_level_select');

    SharedPreferences.setMockInitialValues({
      'journal': ['C', 'B', 'I'],
    });
    await tester.pumpWidget(_wrap(const JournalScreen()));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await _play(tester, 0.3);
    await _shoot(tester, '02b_journal');

    await tester.pumpWidget(_wrap(const GameScreen(level: LevelInfo('sandbox', 'Sandbox', 0))));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await _play(tester, 1);
    final game = tester.widget<GameWidget<JumpGame>>(find.byType(GameWidget<JumpGame>)).game!;
    await _shoot(tester, '03_start');

    // Walk right under the first ledge and charge.
    game.setRight(true);
    await _play(tester, 0.55);
    game.setRight(false);
    game.jumpPress();
    await _play(tester, 0.5);
    await _shoot(tester, '04_charging');
    await _play(tester, 0.15);
    game.jumpRelease();
    await _play(tester, 0.25);
    await _shoot(tester, '05_jump');
    await _play(tester, 1);
    await _shoot(tester, '06_landed');

    // Drop from high up for a brutal death.
    game.sim.hero
      ..x = 340
      ..y = -150
      ..apexY = -150
      ..grounded = false;
    await _play(tester, 1.4);
    await _shoot(tester, '08_death');
    expect(game.sim.dead, isTrue);
    expect(game.overlays.isActive(GameOverlays.death), isTrue);
    game.retryFromCheckpoint();
    await _play(tester, 0.5);
    await _shoot(tester, '09_retry_blood');

    // Room 2: the fake finish.
    game.sim.hero
      ..x = 165
      ..y = -140
      ..apexY = -140
      ..grounded = false;
    await _play(tester, 0.6);
    await _shoot(tester, '10_fake_finish');
    await _play(tester, 1.2);
    await _shoot(tester, '11_fake_finish_drop');

    // Room 3: the Long Game platform, landing on its right half.
    game.sim.hero
      ..x = 160
      ..y = -260
      ..apexY = -260
      ..grounded = false;
    await _play(tester, 0.5);
    await _shoot(tester, '12_long_game');

    // The real finish.
    game.sim.hero
      ..x = 67
      ..y = -320
      ..apexY = -320
      ..grounded = false;
    await _play(tester, 0.6);
    await _play(tester, 1.6);
    await _shoot(tester, '13_level_complete');
    expect(game.result, isNotNull);
    game.pauseGame();
    await tester.pump();
    await _shoot(tester, '14_pause');
  });
}
