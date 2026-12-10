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

/// A sprite with a reference point (e.g. where a pole meets the ground).
class Sprite {
  Sprite(this.image, this.anchor, {this.surface = 0, this.unit});
  final ui.Image image;
  final Offset anchor;

  /// Spikes: rows from the top down to the stone surface, and the columns of
  /// one spike that tiles.
  final double surface;
  final (double, double)? unit;
}

/// The title screen artwork, split into layers (tool/make_title.py).
class TitleArt {
  TitleArt(this.size, this.plate, this.layers, this.heroFoot, this.heroHeight);

  /// Size of the original artwork; everything below is in its pixels.
  final Size size;
  final ui.Image plate;

  /// 'logo', 'sub' and 'tap': each image and its top-left on the artwork.
  final Map<String, (ui.Image, Offset)> layers;

  /// Where the character stands on the artwork, and how tall he is there.
  final Offset heroFoot;
  final double heroHeight;

  static TitleArt? instance;

  static Future<TitleArt?> load() async {
    if (instance != null) return instance;
    try {
      final j = jsonDecode(await rootBundle.loadString('assets/images/art/title.json')) as Map<String, dynamic>;
      final size = (j['size'] as List).cast<num>();
      final layers = <String, (ui.Image, Offset)>{};
      for (final e in (j['layers'] as Map<String, dynamic>).entries) {
        final l = e.value as Map<String, dynamic>;
        final at = (l['at'] as List).cast<num>();
        layers[e.key] = (await ArtAssets._image(l['file'] as String), Offset(at[0].toDouble(), at[1].toDouble()));
      }
      final h = j['hero'] as Map<String, dynamic>;
      return instance = TitleArt(
        Size(size[0].toDouble(), size[1].toDouble()),
        await ArtAssets._image(j['plate'] as String),
        layers,
        Offset((h['x'] as num).toDouble(), (h['y'] as num).toDouble()),
        (h['height'] as num).toDouble(),
      );
    } catch (_) {
      return null;
    }
  }
}

/// The art from the asset book (tool/make_art.py builds it).
class ArtAssets {
  ArtAssets._(this.biomes, this.heroAtlas, this.hero, this.spikes, this.flag);

  final Map<String, BiomeArt> biomes;
  final ui.Image heroAtlas;
  final Map<String, HeroFrame> hero;
  final Sprite? spikes, flag;

  /// Loaded once at start-up; null until then (or if loading failed).
  static ArtAssets? instance;

  static Future<ui.Image> _image(String path) async {
    final data = await rootBundle.load(path);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    return (await codec.getNextFrame()).image;
  }

  static Rect _rect(List<dynamic> r) => Rect.fromLTWH(
    (r[0] as num).toDouble(),
    (r[1] as num).toDouble(),
    (r[2] as num).toDouble(),
    (r[3] as num).toDouble(),
  );

  static Future<ArtAssets?> load() async {
    if (instance != null) return instance;
    try {
      final j = jsonDecode(await rootBundle.loadString('assets/images/art/art.json')) as Map<String, dynamic>;
      final biomes = <String, BiomeArt>{};
      for (final e in (j['biomes'] as Map<String, dynamic>).entries) {
        final b = e.value as Map<String, dynamic>;
        final plats = [
          for (final p in (b['platforms'] as List).cast<Map<String, dynamic>>())
            PlatSprite(
              _rect(p['rect'] as List),
              (p['surface'] as num).toDouble(),
              (p['left'] as num).toDouble(),
              (p['right'] as num).toDouble(),
            ),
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
        frames[e.key] = HeroFrame(
          _rect(f['rect'] as List),
          Offset(a[0].toDouble(), a[1].toDouble()),
          e.key.startsWith('idle') ? 0.83 : 1.0,
        );
      }
      Sprite? spikes, flag;
      final sp = j['spikes'] as Map<String, dynamic>?;
      if (sp != null) {
        final u = (sp['unit'] as List).cast<num>();
        spikes = Sprite(
          await _image(sp['file'] as String),
          Offset.zero,
          surface: (sp['surface'] as num).toDouble(),
          unit: (u[0].toDouble(), u[1].toDouble()),
        );
      }
      final fl = j['flag'] as Map<String, dynamic>?;
      if (fl != null) {
        final a = (fl['anchor'] as List).cast<num>();
        flag = Sprite(await _image(fl['file'] as String), Offset(a[0].toDouble(), a[1].toDouble()));
      }
      return instance = ArtAssets._(biomes, await _image(h['atlas'] as String), frames, spikes, flag);
    } catch (_) {
      return null;
    }
  }

  /// Art for a biome by its display name.
  BiomeArt forBiome(String name) => switch (name) {
    'Blue Ruins' => biomes['blue']!,
    'Clockwork Cathedral' => biomes['clock'] ?? biomes['blue']!,
    'Golden Sanctum' => biomes['gold'] ?? biomes['kingdom']!,
    'Corrupted Sanctum' => biomes['rot'] ?? biomes['depths']!,
    'Hollow Depths' => biomes['depths']!,
    _ => biomes['kingdom']!,
  };
}
