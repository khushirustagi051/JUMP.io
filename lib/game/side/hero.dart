import 'dart:math' as math;
import 'dart:ui';

import 'px.dart';
import 'scene.dart';

/// The wanderer: a small hooded figure with a long red scarf. Sprites face
/// right and are 14 pixels wide; (x, y) of a HeroView is the bottom centre.
abstract final class HeroArt {
  static const Map<String, Color> colors = {
    'k': Color(0xFF0B0910),
    'c': Color(0xFF2B2440),
    'C': Color(0xFF4A3F6E),
    'f': Color(0xFFF2ECE4),
    'e': Color(0xFF0B0910),
    's': Color(0xFFE43B44),
    'S': Color(0xFFA02434),
    'b': Color(0xFF6A4630),
  };

  static const _head = [
    '.....kkkk.....',
    '...kkcCCckk...',
    '..kcCCCCCCck..',
    '.kcCCCCCCCCck.',
    '.kcCkkkkkkCck.',
    '.kckffffffkck.',
    '.kckfeffefkck.',
    '.kckfeffefkck.',
    '.kcckffffkcck.',
  ];

  static const idle = [
    ..._head,
    '..kcssssssck..',
    '.kccsSSsssCck.',
    '.kcccccSsCCck.',
    '.kccccccsCCck.',
    '.kcccccccCCck.',
    '..kccccccCck..',
    '..kcccccccck..',
    '...kbbk.kbbk..',
    '...kkkk.kkkk..',
  ];

  static const charge = [
    ..._head,
    '..kcssssssck..',
    '.kccsSSsssCcck',
    'kcccccSsCCccck',
    'kccccccsCCccck',
    '.kbbbk..kbbbk.',
    '.kkkkk..kkkkk.',
  ];

  static const jump = [
    ..._head,
    '..kcssssssck..',
    '.kccsSSsssCck.',
    'kcccccSsCCcck.',
    'kccccccsCCck..',
    '.kcccccCCck...',
    '..kbbkbbk.....',
    '..kkkkkkk.....',
  ];

  static const fall = [
    ..._head,
    'k.kcssssssck.k',
    'kckccsSSssCkck',
    '.kcccccSsCCck.',
    '.kccccccsCCck.',
    '..kccccccCck..',
    '..kbk....kbk..',
    '..kkk....kkk..',
  ];

  static void draw(Px g, HeroView h, double time) {
    final frame = switch (h.pose) {
      HeroPose.idle || HeroPose.walk || HeroPose.victory || HeroPose.getUp => idle,
      HeroPose.charge || HeroPose.land => charge,
      HeroPose.jump || HeroPose.apex => jump,
      HeroPose.fall || HeroPose.fallLong => fall,
    };
    final flip = h.facing < 0;
    final x0 = (h.x - 7).roundToDouble();
    final y0 = (h.y - frame.length).roundToDouble();

    // Long scarf trailing behind, waving.
    final back = flip ? 1.0 : -1.0;
    final startX = flip ? x0 + 12 : x0 + 1;
    final lift = switch (h.pose) {
      HeroPose.fall || HeroPose.fallLong => -1.2,
      HeroPose.jump || HeroPose.apex => 0.9,
      _ => 0.35,
    };
    for (var i = 0; i < 9; i++) {
      final wave = math.sin(time * 9 - i * 0.8) * (0.4 + i * 0.22);
      final sx = startX + back * (i + 1);
      final sy = y0 + 10 + i * lift * 0.5 + wave;
      g.dot(sx, sy, i.isEven ? colors['s']! : colors['S']!);
      if (i < 6) g.dot(sx, sy + 1, colors['S']!);
    }
    g.sprite(frame, x0, y0, colors, flip: flip);

    if (h.pose == HeroPose.charge && h.charge > 0) {
      final bx = (h.x - 9).roundToDouble(), by = y0 - 7;
      g.rect(bx - 1, by - 1, 20, 5, colors['k']!);
      g.rect(bx, by, 18, 3, const Color(0xFF2B2440));
      final fill = (18 * h.charge).roundToDouble();
      final col = Color.lerp(const Color(0xFFFFE08A), const Color(0xFFFF4A3A), h.charge)!;
      g.rect(bx, by, fill, 3, col);
      g.rect(bx, by, fill, 1, Color.lerp(col, const Color(0xFFFFFFFF), 0.45)!);
    }
  }
}
