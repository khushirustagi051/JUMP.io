import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';

/// A platform piece on a biome's sheet.
class PlatSprite {
  PlatSprite(this.src, this.surface, this.left, this.right);

  /// Where it is on the sheet, in sheet pixels.
  final Rect src;

  /// Rows from the top of [src] down to the walking surface.
  final double surface;

  /// Columns where the slab itself starts and ends (vines may hang outside).
  final double left, right;

  double get slab => right - left;
}

/// Backdrop, platform sheet and named pieces for one biome.
class BiomeArt {
  BiomeArt(this.backdrop, this.sheet, this.platforms, this.parts);
  final ui.Image backdrop;
  final ui.Image sheet;

  /// Sorted narrowest slab first.
  final List<PlatSprite> platforms;
  final Map<String, Rect> parts;
}

class HeroFrame {
  HeroFrame(this.src, this.anchor, this.scale);
  final Rect src;

  /// Bottom centre of the feet, in frame pixels.
  final Offset anchor;

  /// Size correction (the idle row is drawn larger on the design sheet).
  final double scale;
}

/// The art from the asset book (tool/make_art.py builds it).
class ArtAssets {
  ArtAssets._(this.biomes, this.heroAtlas, this.hero);

  final Map<String, BiomeArt> biomes;
  final ui.Image heroAtlas;
  final Map<String, HeroFrame> hero;

  /// Loaded once at start-up; null until then (or if loading failed).
  static ArtAssets? instance;

  static Future<ui.Image> _image(String path) async {
    final data = await rootBundle.load(path);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    return (await codec.getNextFrame()).image;
  }

  static Rect _rect(List<dynamic> r) =>
      Rect.fromLTWH((r[0] as num).toDouble(), (r[1] as num).toDouble(), (r[2] as num).toDouble(), (r[3] as num).toDouble());

  static Future<ArtAssets?> load() async {
    if (instance != null) return instance;
    try {
      final j = jsonDecode(await rootBundle.loadString('assets/images/art/art.json')) as Map<String, dynamic>;
      final biomes = <String, BiomeArt>{};
      for (final e in (j['biomes'] as Map<String, dynamic>).entries) {
        final b = e.value as Map<String, dynamic>;
        final plats = [
          for (final p in (b['platforms'] as List).cast<Map<String, dynamic>>())
            PlatSprite(_rect(p['rect'] as List), (p['surface'] as num).toDouble(), (p['left'] as num).toDouble(),
                (p['right'] as num).toDouble()),
        ]..sort((a, b) => a.slab.compareTo(b.slab));
        biomes[e.key] = BiomeArt(
          await _image(b['backdrop'] as String),
          await _image(b['sheet'] as String),
          plats,
          (b['parts'] as Map<String, dynamic>).map((k, v) => MapEntry(k, _rect(v as List))),
        );
      }
      final h = j['hero'] as Map<String, dynamic>;
      final frames = <String, HeroFrame>{};
      for (final e in (h['frames'] as Map<String, dynamic>).entries) {
        final f = e.value as Map<String, dynamic>;
        final a = (f['anchor'] as List).cast<num>();
        frames[e.key] = HeroFrame(_rect(f['rect'] as List), Offset(a[0].toDouble(), a[1].toDouble()),
            e.key.startsWith('idle') ? 0.83 : 1.0);
      }
      return instance = ArtAssets._(biomes, await _image(h['atlas'] as String), frames);
    } catch (_) {
      return null;
    }
  }

  /// Art for a biome by its display name.
  BiomeArt forBiome(String name) => switch (name) {
        'Blue Ruins' => biomes['blue']!,
        'Hollow Depths' => biomes['depths']!,
        _ => biomes['kingdom']!,
      };
}
