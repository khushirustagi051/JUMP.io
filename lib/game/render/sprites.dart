import 'dart:ui';

/// The runner, seen from behind, as 8-wide pixel grids. '.' is empty.
abstract final class RunnerSprites {
  static const List<String> runA = [
    '..rrrr..',
    '.rrrrrr.',
    '.hhhhhh.',
    '..hhhh..',
    '.yyyyyy.',
    'syyyyyys',
    's.yYYy.s',
    '..yyyy..',
    '..bbbb..',
    '..b..b..',
    '.bb...b.',
    '.ww...w.',
  ];

  static const List<String> runB = [
    '..rrrr..',
    '.rrrrrr.',
    '.hhhhhh.',
    '..hhhh..',
    '.yyyyyy.',
    'syyyyyys',
    's.yYYy.s',
    '..yyyy..',
    '..bbbb..',
    '..b..b..',
    '.b...bb.',
    '.w...ww.',
  ];

  static const List<String> jump = [
    '..rrrr..',
    '.rrrrrr.',
    's.hhhh.s',
    's.hhhh.s',
    'syyyyyys',
    '.yyyyyy.',
    '..yYYy..',
    '..yyyy..',
    '..bbbb..',
    '.bb..bb.',
    '.ww..ww.',
    '........',
  ];

  static const List<String> slide = [
    '..rrrr..',
    '.rhhhhr.',
    'syyyyyys',
    '.yYYYYy.',
    'bbbbbbbb',
    'ww....ww',
  ];

  static const Map<String, Color> colors = {
    'r': Color(0xFFE43B44),
    'h': Color(0xFF5A3A2A),
    's': Color(0xFFF2C29A),
    'y': Color(0xFFFFCD75),
    'Y': Color(0xFFE0A84A),
    'b': Color(0xFF3B5DC9),
    'w': Color(0xFFF4F4F4),
  };
}
