// Synthesises JUMP's sound effects into assets/audio/sfx/.
//
//   dart run tool/make_sfx.dart
//
// Modern and soft: air whooshes, felt thuds, stone rubble, chimes with
// reverb. Everything is generated here, so the sounds are original.
import 'dart:math' as math;

import 'sound.dart';

void save(String name, Buf b, {double peak = 0.8}) {
  normalize(b, peak);
  fadeEnds(b);
  writeWav('assets/audio/sfx/$name.wav', b);
}

void main() {
  // Charge: air gathering, a slow rising breath with a faint low hum.
  final charge = Buf(0.7)
    ..mix(noise(0.7, cutoff: (t) => 250 + 1100 * t * t, q: 1.4, env: (t) => math.min(1, t * 2.2) * (1 - t * 0.2)), 0)
    ..mix(sine(0.7, 110, 165, env: (t) => math.min(1, t * 3) * 0.25), 0);
  save('charge', charge, peak: 0.35);

  // Jump: a quick upward whoosh.
  final jump = Buf(0.32)
    ..mix(noise(0.32, cutoff: (t) => 500 + 2600 * t, q: 1.1, env: perc(0.12, 7)), 0)
    ..mix(noise(0.07, cutoff: (_) => 300, mode: 'low', env: perc(0.1, 10), gain: 0.6), 0);
  save('jump', jump, peak: 0.55);

  // Land: a soft felt thud with a little grit.
  final land = Buf(0.22)
    ..mix(sine(0.22, 95, 45, env: perc(0.02, 9)), 0)
    ..mix(noise(0.09, cutoff: (t) => 900 - 500 * t, mode: 'low', env: perc(0.03, 8), gain: 0.5), 0);
  save('land', land, peak: 0.6);

  // Bump: a dull knock against stone.
  final bump = Buf(0.16)
    ..mix(sine(0.16, 150, 80, env: perc(0.01, 11)), 0)
    ..mix(noise(0.05, cutoff: (_) => 1200, mode: 'low', env: perc(0.02, 10), gain: 0.7), 0);
  save('bump', bump, peak: 0.5);

  // Crumble: stone cracking and rubble falling away.
  final rnd = math.Random(3);
  final crumble = Buf(0.9)
    ..mix(noise(0.9, cutoff: (t) => 500 - 300 * t, mode: 'low', env: perc(0.04, 3.5), gain: 0.6), 0)
    ..mix(sine(0.5, 60, 40, env: perc(0.02, 5), gain: 0.5), 0);
  for (var i = 0; i < 12; i++) {
    final at = rnd.nextDouble() * 0.6;
    final c = 700 + rnd.nextDouble() * 1800;
    crumble.mix(noise(0.05, cutoff: (_) => c, q: 2, env: perc(0.05, 12), gain: 0.9 * (1 - at)), at);
  }
  save('crumble', crumble, peak: 0.65);

  // Trap: a metallic scrape and a low, mocking resonance.
  final trap = Buf(0.9)
    ..mix(noise(0.18, cutoff: (t) => 5000 - 2500 * t, mode: 'high', env: perc(0.05, 6), gain: 0.4), 0)
    ..mix(bell(311, 0.9, gain: 0.25, bright: 0.6), 0.02)
    ..mix(bell(440, 0.7, gain: 0.12, bright: 0.5), 0.02)
    ..mix(sine(0.25, 70, 45, env: perc(0.02, 7), gain: 0.5), 0);
  save('trap', reverb(trap, wet: 0.25, tail: 0.6), peak: 0.55);

  // Splat: a heavy wet impact.
  final splat = Buf(0.6)
    ..mix(sine(0.35, 85, 32, env: perc(0.01, 6)), 0)
    ..mix(noise(0.25, cutoff: (t) => 1600 - 1100 * t, mode: 'low', env: perc(0.01, 9), gain: 0.9), 0);
  for (var i = 0; i < 5; i++) {
    final at = 0.04 + i * 0.05 + rnd.nextDouble() * 0.03;
    final c = 300 + rnd.nextDouble() * 500;
    splat.mix(noise(0.06, cutoff: (_) => c, q: 4, env: perc(0.2, 10), gain: 0.5), at);
  }
  save('splat', splat, peak: 0.8);

  // Checkpoint: two soft chimes.
  final cp = Buf(0.8)
    ..mix(bell(midi(76), 1.2, gain: 0.3), 0)
    ..mix(bell(midi(83), 1.4, gain: 0.25), 0.12);
  save('checkpoint', reverb(cp, wet: 0.45, tail: 1.2), peak: 0.45);

  // Fake finish: a bright, convincing victory chime (that's the joke).
  final ff = Buf(1.4);
  for (final (i, n) in [72, 76, 79, 84].indexed) {
    ff.mix(bell(midi(n), 1.4, gain: 0.25), i * 0.09);
  }
  ff.mix(pad([midi(60), midi(64), midi(67)], 1.4, gain: 0.05, cutoff: 2200, attack: 0.25), 0.2);
  save('fakeFinish', reverb(ff, wet: 0.45, tail: 1.5), peak: 0.5);

  // Level complete: a warmer, longer swell.
  final lc = Buf(2.6);
  for (final (i, n) in [62, 66, 69, 74, 78].indexed) {
    lc.mix(bell(midi(n), 2.0, gain: 0.22), i * 0.12);
  }
  lc.mix(pad([midi(50), midi(57), midi(62), midi(66)], 2.6, gain: 0.06, cutoff: 1800, attack: 0.3), 0.3);
  save('levelComplete', reverb(lc, wet: 0.5, tail: 2), peak: 0.55);

  // UI tap: a soft, short click.
  final tap = Buf(0.06)
    ..mix(noise(0.02, cutoff: (_) => 3200, q: 2, env: perc(0.05, 14), gain: 0.6), 0)
    ..mix(sine(0.04, 1100, 900, env: perc(0.05, 12), gain: 0.3), 0);
  save('uiTap', tap, peak: 0.35);
}
