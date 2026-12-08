// SHARED CONTRACT: the list of levels. See game_contract.dart for the rules.
import 'package:flutter/foundation.dart';

@immutable
class LevelInfo {
  const LevelInfo(this.id, this.name, this.index);

  /// File name without extension in assets/levels/.
  final String id;
  final String name;
  final int index;
}

/// level_00 and level_01 are written by the game developer (Person A),
/// level_02 to level_04 by the content developer (Person C).
const List<LevelInfo> levelCatalog = [
  LevelInfo('level_00', 'Trust Issues', 0),
  LevelInfo('level_01', 'Betrayal Boulevard', 1),
  LevelInfo('level_02', 'Now You See Me', 2),
  LevelInfo('level_03', 'Spin Doctor', 3),
  LevelInfo('level_04', 'The Long Con', 4),
];
