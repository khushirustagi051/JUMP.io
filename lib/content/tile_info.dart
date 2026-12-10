// Names, descriptions and colours for each platform type.
import 'package:flutter/foundation.dart';

import '../contracts/game_contract.dart';

@immutable
class TileInfo {
  const TileInfo({required this.name, required this.description, required this.color, required this.symbol});

  /// Title, e.g. "The Betrayal".
  final String name;

  /// One or two short sentences, under 90 characters.
  final String description;

  /// ARGB colour for an icon, e.g. 0xFFB13E53.
  final int color;

  /// One character drawn on the icon in the pixel font.
  final String symbol;
}

const Map<TileCode, TileInfo> tileInfo = {
  TileCode.safe: TileInfo(name: 'Safe', description: 'A normal platform. Probably.', color: 0xFFA7F070, symbol: '='),
  TileCode.wall: TileInfo(
    name: 'Wall',
    description: 'Solid stone. The only honest thing here.',
    color: 0xFF566C86,
    symbol: '#',
  ),
  TileCode.betrayal: TileInfo(
    name: 'The Betrayal',
    description: 'Slides away as you jump at it. Aim where it will go.',
    color: 0xFFB13E53,
    symbol: 'B',
  ),
  TileCode.halfGone: TileInfo(
    name: 'Half Gone',
    description: 'The half you land on drops. Walk to the other half.',
    color: 0xFFEF7D57,
    symbol: 'H',
  ),
  TileCode.fakeConfidence: TileInfo(
    name: 'Fake Confidence',
    description: 'Collapses a moment after you land. Jump off fast.',
    color: 0xFFFFCD75,
    symbol: 'C',
  ),
  TileCode.spinCycle: TileInfo(
    name: 'The Spin Cycle',
    description: 'Flips over if you stand on it too long.',
    color: 0xFF41A6F6,
    symbol: 'R',
  ),
  TileCode.invisible: TileInfo(
    name: 'Invisible Betrayal',
    description: 'Only shows once you stand on it. Remember where.',
    color: 0xFF94B0C2,
    symbol: 'I',
  ),
  TileCode.delayedTroll: TileInfo(
    name: 'The Delayed Troll',
    description: 'Landing here arms spikes on the ledge above.',
    color: 0xFF38B764,
    symbol: 'D',
  ),
  TileCode.spikes: TileInfo(
    name: 'Spikes',
    description: 'Pointy side up. Do not land.',
    color: 0xFFD0D0E0,
    symbol: '^',
  ),
  TileCode.gravity: TileInfo(
    name: 'Gravity Issues',
    description: 'Gravity is weaker here. You jump much higher.',
    color: 0xFF5D275D,
    symbol: 'G',
  ),
  TileCode.pattern: TileInfo(
    name: 'The Long Game',
    description: 'Looks normal. Reacts to how you use it. Remember what it did.',
    color: 0xFFB08AFF,
    symbol: '?',
  ),
  TileCode.fakeFinish: TileInfo(
    name: 'Fake Finish',
    description: 'Looks like the end. It is not.',
    color: 0xFFF4F4F4,
    symbol: 'F',
  ),
};
