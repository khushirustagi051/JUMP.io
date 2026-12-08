// OWNED BY PERSON C. Text and colours for the Pattern Journal and the
// level-complete screen. Improve the descriptions; keep every key.
import 'package:flutter/foundation.dart';

import '../contracts/game_contract.dart';

@immutable
class TileInfo {
  const TileInfo({
    required this.name,
    required this.description,
    required this.color,
    required this.symbol,
  });

  /// Shown as the slot title, e.g. "The Betrayal".
  final String name;

  /// One or two short sentences, under 90 characters.
  final String description;

  /// ARGB colour for the journal icon, e.g. 0xFFB13E53.
  final int color;

  /// One character drawn on the icon in the pixel font.
  final String symbol;
}

const Map<TileCode, TileInfo> tileInfo = {
  TileCode.safe: TileInfo(name: 'Safe', description: 'A normal platform. Probably.', color: 0xFFA7F070, symbol: 'S'),
  TileCode.betrayal: TileInfo(name: 'The Betrayal', description: 'Slides to the side as you approach.', color: 0xFFB13E53, symbol: 'B'),
  TileCode.halfGone: TileInfo(name: 'Half Gone', description: 'The far half vanishes when you land.', color: 0xFFEF7D57, symbol: 'H'),
  TileCode.fakeConfidence: TileInfo(name: 'Fake Confidence', description: 'Collapses right after you land.', color: 0xFFFFCD75, symbol: 'C'),
  TileCode.spinCycle: TileInfo(name: 'The Spin Cycle', description: 'Spins and pushes you a lane over.', color: 0xFF41A6F6, symbol: 'R'),
  TileCode.invisible: TileInfo(name: 'Invisible Betrayal', description: 'Only visible once you stand on it.', color: 0xFF94B0C2, symbol: 'I'),
  TileCode.gravity: TileInfo(name: 'Gravity Issues', description: 'Changes how high you jump.', color: 0xFF5D275D, symbol: 'G'),
  TileCode.delayedTroll: TileInfo(name: 'The Delayed Troll', description: 'Arms a trap a few rows ahead.', color: 0xFF38B764, symbol: 'D'),
  TileCode.fakeFinish: TileInfo(name: 'Fake Finish', description: 'Looks like the end. It is not.', color: 0xFFF4F4F4, symbol: 'F'),
  TileCode.gap: TileInfo(name: 'Gap', description: 'Nothing here. Jump.', color: 0xFF1A1C2C, symbol: 'X'),
  TileCode.barrier: TileInfo(name: 'Barrier', description: 'Jump over it.', color: 0xFF566C86, symbol: 'J'),
  TileCode.lowBar: TileInfo(name: 'Low Bar', description: 'Slide under it.', color: 0xFF333C57, symbol: 'L'),
};
