// Death messages, picked by what killed the player. Keep each under 60
// characters: the screen is only 180 pixels wide.
import 'dart:math';

import '../contracts/game_contract.dart';

const Map<DeathCause, List<String>> deathMessages = {
  DeathCause.fell: [
    'The floor was more of a suggestion.',
    'Gravity: undefeated.',
    'You found the bottom. Again.',
    'That was a long way down. You noticed.',
    'Bold of you to assume you could fly.',
    'The ground thanks you for visiting.',
    'Down is also a direction, technically.',
  ],
  DeathCause.spikes: [
    'Pointy side up. Every time.',
    'You landed with real conviction.',
    'The spikes were not decorative.',
    'Acupuncture, but committed.',
    'Those were sharp. Who knew. Everyone.',
    'Ouch is an understatement.',
  ],
  DeathCause.betrayal: [
    'That platform had commitment issues.',
    'It saw you coming. It left.',
    'Trust no ledge.',
    'It ghosted you. Literally.',
    'The platform swiped left.',
    'It moved. You did not.',
  ],
  DeathCause.halfGone: [
    'Half a platform is still no platform.',
    'You picked the wrong half.',
    'It met you halfway. Then left.',
    'Fifty percent floor, hundred percent fall.',
    'Some platforms do half the work.',
    'You stood on the bit that quit.',
  ],
  DeathCause.fakeConfidence: [
    'It looked so sure of itself.',
    'Crumbled under pressure. Yours.',
    'All bark, no floor.',
    'It was held together by vibes.',
    'Solid for exactly one second.',
    'You were too heavy. Emotionally.',
  ],
  DeathCause.spinCycle: [
    'Wash, rinse, fall.',
    'You got flipped.',
    'Round and round and down.',
    'Should have read the spin cycle label.',
    'It did a little twirl. You did not.',
    'Dizzy? Briefly.',
  ],
  DeathCause.invisible: [
    'You trusted the void. The void said no.',
    'Nothing was there. Shocking.',
    'Invisible floor, visible failure.',
    'You walked on faith. Faith fell.',
    'The air did not hold you.',
    'Now you see it. Now you splat.',
  ],
  DeathCause.gravity: [
    'Gravity is more of a suggestion here.',
    'Floaty right up to the end.',
    'Physics had other plans.',
    'Up was easy. Down was not.',
    'You out-jumped your own common sense.',
    'Low gravity, high stakes.',
  ],
  DeathCause.delayedTroll: [
    'It was waiting for you.',
    'The trap had patience. You did not.',
    'Spikes on a timer. Rude.',
    'That one was planned in advance.',
    'Delayed, not denied.',
    'You set it off two jumps ago.',
  ],
  DeathCause.fakeFinish: [
    'You were SO close. (You weren\'t.)',
    'Congratulations! Just kidding.',
    'The flag lied. Flags do that.',
    'Victory was a rental.',
    'Level complete. Floor incomplete.',
    'Celebrated too early.',
  ],
};

/// Picks a message for [cause], never repeating [previous] when it can avoid it.
String pickDeathMessage(DeathCause cause, {String? previous, Random? random}) {
  final options = deathMessages[cause] ?? const ['Oops.'];
  final rng = random ?? Random();
  final fresh = options.where((m) => m != previous).toList();
  final pool = fresh.isEmpty ? options : fresh;
  return pool[rng.nextInt(pool.length)];
}
