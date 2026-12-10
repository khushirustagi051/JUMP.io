// Renders every room of every level side by side (bottom room on the left)
// into build/levels/<id>.png, so map designs can be reviewed as real screens.
//
//   flutter test test/screenshots/level_overview_test.dart --dart-define=SCREENSHOTS=true
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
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
  });

  testWidgets('level overviews', skip: !_enabled, (tester) async {
    final files = Directory('assets/levels').listSync().whereType<File>().where((f) => f.path.endsWith('.json'));
    for (final f in files) {
      final level = LevelData.fromJson(jsonDecode(f.readAsStringSync()) as Map<String, dynamic>);
      final w = GameWorld(level);
      for (final b in w.bodies) {
        b.view.found = true; // show invisible platforms as outlines
      }
      const h = 390, gapPx = 6;
      final n = level.rooms.length;
      final rec = ui.PictureRecorder();
      final c = ui.Canvas(rec);
      final r = SideRenderer();
      for (var i = 0; i < n; i++) {
        final camY = LevelData.roomTop(i) - (h - LevelData.roomHeight) / 2;
        final scene = SideScene(
          biome: GameWorld.biomeNamed(level.rooms[i].biome),
          seed: i * 13 + 5,
          time: 1,
          camY: camY,
          plats: [for (final b in w.bodies) b.view],
          decor: w.decor,
          hero: i == 0 ? w.heroView() : null,
          gravityZones: [for (final z in level.zones) (z.x, z.y, z.w, z.h)],
          flags: [
            for (final fl in w.fakeFlags) (fl.marker.x - 1, fl.marker.y),
            (level.finish.x - 1, level.finish.y),
          ],
          banner: 'SCREEN ${i + 1}',
        );
        c.save();
        c.translate(i * (SideRenderer.width + gapPx).toDouble(), 0);
        r.drawWorld(c, scene, SideRenderer.width, h);
        c.restore();
      }
      final pic = rec.endRecording();
      final img = await tester.runAsync(() => pic.toImage(n * (SideRenderer.width + gapPx), h));
      final bytes = await tester.runAsync(() => img!.toByteData(format: ui.ImageByteFormat.png));
      File('build/levels/${level.id}.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(bytes!.buffer.asUint8List());
    }
  });
}
