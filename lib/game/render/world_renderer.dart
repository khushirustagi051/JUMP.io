import 'dart:ui';

import '../side/scene.dart';

/// Draws a [SideScene] onto the screen. Two looks share this interface:
/// the original pixel art (SideRenderer) and the smooth art (SmoothRenderer).
abstract interface class WorldRenderer {
  void render(Canvas canvas, Size screen, SideScene scene, {double shakeX = 0, double shakeY = 0});
  void dispose();
}

/// Which look the game uses. Build with --dart-define=PIXEL_ART=true to get
/// the original pixel art back.
const bool usePixelArt = bool.fromEnvironment('PIXEL_ART');
