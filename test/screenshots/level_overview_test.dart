// Renders every level as its map: each room drawn where it sits, with the
// real art, into build/levels/<id>.png, so designs can be reviewed.
//
//   flutter test test/screenshots/level_overview_test.dart --dart-define=SCREENSHOTS=true
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jump/game/art/art_assets.dart';
import 'package:jump/game/art/art_renderer.dart';
import 'package:jump/game/level/level_data.dart';
import 'package:jump/game/side/scene.dart';
import 'package:jump/game/side/side_renderer.dart';
import 'package:jump/game/world/world.dart';

const _enabled = bool.fromEnvironment('SCREENSHOTS');

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final loader = FontLoader('PressStart2P')..addFont(rootBundle.load('assets/fonts/PressStart2P-Regular.ttf'));
    await loader.load();
    final gothic = FontLoader('GrenzeGotisch')..addFont(rootBundle.load('assets/fonts/GrenzeGotisch.ttf'));
    await gothic.load();
  });

  testWidgets('level maps', skip: !_enabled, (tester) async {
    await tester.runAsync(ArtAssets.load);
    final files = Directory('assets/levels').listSync().whereType<File>().where((f) => f.path.endsWith('.json'));
    for (final f in files) {
      final level = LevelData.fromJson(jsonDecode(f.readAsStringSync()) as Map<String, dynamic>);
      final world = GameWorld(level);
      for (final b in world.bodies) {
        b.view.hidden = false; // show invisible platforms in the overview
      }
      // Each room as it would look on a phone screen (the room plus margins).
      const pw = 720.0, ph = 392.0, gap = 10.0;
      const vh = SideRenderer.minViewHeight;
      final minX = level.rooms.map((r) => r.rx).reduce((a, b) => a < b ? a : b);
      final maxX = level.rooms.map((r) => r.rx).reduce((a, b) => a > b ? a : b);
      final minY = level.rooms.map((r) => r.ry).reduce((a, b) => a < b ? a : b);
      final maxY = level.rooms.map((r) => r.ry).reduce((a, b) => a > b ? a : b);
      final cols = maxX - minX + 1, rows = maxY - minY + 1;
      final rec = ui.PictureRecorder();
      final c = ui.Canvas(rec);
      c.drawRect(
        ui.Rect.fromLTWH(0, 0, cols * (pw + gap), rows * (ph + gap)),
        ui.Paint()..color = const ui.Color(0xFF101018),
      );
      for (var i = 0; i < level.rooms.length; i++) {
        final r = level.rooms[i];
        final renderer = makeWorldRenderer();
        final scene = SideScene(
          biome: GameWorld.biomeNamed(r.biome),
          seed: i * 13 + 5,
          time: 1,
          camX: r.left,
          camY: r.top - (vh - LevelData.roomHeight) / 2,
          plats: world.platViews(),
          decor: world.decor,
          hero: i == 0 ? world.heroView() : null,
          gravityZones: [for (final z in level.zones) (z.x, z.y, z.w, z.h)],
          flags: [
            for (final fl in world.fakeFlags) (fl.marker.x - 1, fl.marker.y),
            (level.finish.x - 1, level.finish.y),
          ],
          banner: 'ROOM ${i + 1}  (${r.rx},${r.ry})',
          roomLeft: r.left,
          walls: true,
          wallLeft: !level.hasRoom(r.rx - 1, r.ry),
          wallRight: !level.hasRoom(r.rx + 1, r.ry),
        );
        c.save();
        c.translate((r.rx - minX) * (pw + gap), (maxY - r.ry) * (ph + gap));
        c.clipRect(const ui.Rect.fromLTWH(0, 0, pw, ph));
        renderer.render(c, const ui.Size(pw, ph), scene);
        c.restore();
      }
      final pic = rec.endRecording();
      final img = await tester.runAsync(() => pic.toImage((cols * (pw + gap)).round(), (rows * (ph + gap)).round()));
      final bytes = await tester.runAsync(() => img!.toByteData(format: ui.ImageByteFormat.png));
      File('build/levels/${level.id}.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(bytes!.buffer.asUint8List());
    }
  });
}
