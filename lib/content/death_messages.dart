// OWNED BY PERSON C. Expand every list to at least 6 messages (FR-62).
// Keep each message under 60 characters: the screen is only 180 pixels wide.
import 'dart:math';

import '../contracts/game_contract.dart';

const Map<DeathCause, List<String>> deathMessages = {
  DeathCause.fell: ['The floor was more of a suggestion.'],
  DeathCause.barrier: ['That wall did not move. Shocking.'],
  DeathCause.lowBar: ['You set the bar too high. Literally.'],
  DeathCause.betrayal: ['That platform had commitment issues.'],
  DeathCause.halfGone: ['Half a platform is still no platform.'],
  DeathCause.fakeConfidence: ['It looked so sure of itself.'],
  DeathCause.spinCycle: ['Wash, rinse, fall.'],
  DeathCause.invisible: ['You trusted the void. The void said no.'],
  DeathCause.gravity: ['Gravity is more of a suggestion here.'],
  DeathCause.delayedTroll: ['It was waiting for you.'],
  DeathCause.fakeFinish: ['You were SO close. (You weren\'t.)'],
};

/// Picks a message for [cause], never repeating [previous] when it can avoid it.
String pickDeathMessage(DeathCause cause, {String? previous, Random? random}) {
  final options = deathMessages[cause] ?? const ['Oops.'];
  final rng = random ?? Random();
  final fresh = options.where((m) => m != previous).toList();
  final pool = fresh.isEmpty ? options : fresh;
  return pool[rng.nextInt(pool.length)];
}
