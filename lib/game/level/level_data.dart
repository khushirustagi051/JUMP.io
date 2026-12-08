import 'dart:convert';
import 'dart:ui' show Color;

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import '../../contracts/game_contract.dart';

/// One entry of a level's "lanes" list (docs/LEVEL_FORMAT.md).
class LaneEntry {
  const LaneEntry({
    required this.lane,
    required this.from,
    required this.to,
    required this.pattern,
    this.offset = 0,
    this.reverse = false,
  });

  factory LaneEntry.fromJson(Map<String, dynamic> j) => LaneEntry(
        lane: j['lane'] as int,
        from: j['from'] as int,
        to: j['to'] as int,
        pattern: j['pattern'] as String,
        offset: (j['offset'] as int?) ?? 0,
        reverse: (j['reverse'] as bool?) ?? false,
      );

  final int lane;
  final int from;
  final int to;
  final String pattern;
  final int offset;
  final bool reverse;
}

/// A parsed level file. See docs/LEVEL_FORMAT.md.
class LevelData {
  const LevelData({
    required this.id,
    required this.name,
    required this.speed,
    required this.gravity,
    required this.finishRow,
    required this.minTimeMs,
    required this.parTimeMs,
    required this.deathTarget,
    required this.palette,
    required this.patterns,
    required this.lanes,
    required this.rows,
    required this.checkpoints,
    required this.params,
  });

  factory LevelData.fromJson(Map<String, dynamic> j) {
    final patterns = <String, List<TileCode>>{};
    (j['patterns'] as Map<String, dynamic>).forEach((k, v) {
      patterns[k] = [for (final c in v as List) TileCode.fromCode(c as String)];
    });
    final rows = <int, List<TileCode>>{};
    ((j['rows'] as Map<String, dynamic>?) ?? const {}).forEach((k, v) {
      final parts = (v as String).trim().split(RegExp(r'\s+'));
      if (parts.length != 3) {
        throw FormatException('Row $k must have 3 codes, got "$v"');
      }
      rows[int.parse(k)] = [for (final c in parts) TileCode.fromCode(c)];
    });
    final params = <TileCode, Map<String, Object?>>{};
    ((j['params'] as Map<String, dynamic>?) ?? const {}).forEach((k, v) {
      params[TileCode.fromCode(k)] = Map<String, Object?>.from(v as Map);
    });
    final lanes = [
      for (final e in (j['lanes'] as List? ?? const []))
        LaneEntry.fromJson(e as Map<String, dynamic>),
    ];
    for (final e in lanes) {
      if (!patterns.containsKey(e.pattern)) {
        throw FormatException('Lane entry uses unknown pattern "${e.pattern}"');
      }
    }
    final palette = [
      for (final c in j['palette'] as List) _parseColor(c as String),
    ];
    if (palette.length < 4) {
      throw const FormatException('A palette needs at least 4 colours');
    }
    return LevelData(
      id: j['id'] as String,
      name: j['name'] as String,
      speed: (j['speed'] as num).toDouble(),
      gravity: ((j['gravity'] as num?) ?? 1).toDouble(),
      finishRow: j['finishRow'] as int,
      minTimeMs: j['minTimeMs'] as int,
      parTimeMs: j['parTimeMs'] as int,
      deathTarget: j['deathTarget'] as int,
      palette: palette,
      patterns: patterns,
      lanes: lanes,
      rows: rows,
      checkpoints: [for (final c in (j['checkpoints'] as List? ?? const [])) c as int],
      params: params,
    );
  }

  /// Loads `assets/levels/<id>.json`.
  static Future<LevelData> load(String id, {AssetBundle? bundle}) async {
    final text = await (bundle ?? rootBundle).loadString('assets/levels/$id.json');
    return LevelData.fromJson(jsonDecode(text) as Map<String, dynamic>);
  }

  final String id;
  final String name;

  /// Rows per second as written in the file (scaled by the game).
  final double speed;
  final double gravity;
  final int finishRow;
  final int minTimeMs;
  final int parTimeMs;
  final int deathTarget;
  final List<Color> palette;
  final Map<String, List<TileCode>> patterns;
  final List<LaneEntry> lanes;
  final Map<int, List<TileCode>> rows;
  final List<int> checkpoints;
  final Map<TileCode, Map<String, Object?>> params;

  double param(TileCode code, String key, double fallback) {
    final v = params[code]?[key];
    return v is num ? v.toDouble() : fallback;
  }

  String paramString(TileCode code, String key, String fallback) {
    final v = params[code]?[key];
    return v is String ? v : fallback;
  }

  static Color _parseColor(String hex) {
    final m = RegExp(r'^#([0-9a-fA-F]{6})$').firstMatch(hex);
    if (m == null) throw FormatException('Bad colour "$hex"');
    return Color(0xFF000000 | int.parse(m.group(1)!, radix: 16));
  }
}
