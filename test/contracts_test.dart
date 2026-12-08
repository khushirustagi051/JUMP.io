import 'package:flutter_test/flutter_test.dart';
import 'package:jump/content/death_messages.dart';
import 'package:jump/content/tile_info.dart';
import 'package:jump/contracts/game_contract.dart';

void main() {
  test('every tile code round-trips', () {
    for (final t in TileCode.values) {
      expect(TileCode.fromCode(t.code), t);
    }
  });

  test('every death cause has a message under 60 characters', () {
    for (final cause in DeathCause.values) {
      final list = deathMessages[cause];
      expect(list, isNotNull, reason: '$cause has no messages');
      expect(list, isNotEmpty);
      for (final m in list!) {
        expect(m.length, lessThan(60), reason: m);
      }
    }
  });

  test('death message avoids repeating the previous one', () {
    final cause = DeathCause.values.firstWhere((c) => deathMessages[c]!.length > 1, orElse: () => DeathCause.fell);
    final list = deathMessages[cause]!;
    if (list.length < 2) return;
    for (var i = 0; i < 20; i++) {
      expect(pickDeathMessage(cause, previous: list.first), isNot(list.first));
    }
  });

  test('every tile code has journal info', () {
    for (final t in TileCode.values) {
      expect(tileInfo[t], isNotNull, reason: '$t has no TileInfo');
    }
  });
}
