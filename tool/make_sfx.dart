// Synthesises the game's 8-bit sound effects into assets/audio/sfx/.
//
//   dart run tool/make_sfx.dart
//
// Everything is generated here from oscillators and noise, so the sounds
// are original to this project.
import 'synth.dart';

void write(String name, Buf b) => writeWav('assets/audio/sfx/$name.wav', b);


void main() {
  // Charge: a rising, wobbling hum while the jump charges.
  final charge = Buf(0.65);
  tone(charge, 0, 0.65, 160, 620, vol: 0.18, duty: 0.25, vibrato: 14, release: 0.08);
  write('charge', charge);

  // Jump: quick upward chirp.
  final jump = Buf(0.16);
  tone(jump, 0, 0.16, 260, 820, vol: 0.32, duty: 0.25);
  write('jump', jump);

  // Land: soft thud.
  final land = Buf(0.09);
  tone(land, 0, 0.09, 140, 60, vol: 0.35, triangle: true);
  noise(land, 0, 0.06, vol: 0.18, hold0: 6, hold1: 14, decay: 6);
  write('land', land);

  // Bump: hitting a wall.
  final bump = Buf(0.07);
  tone(bump, 0, 0.07, 110, 80, vol: 0.35, duty: 0.5);
  noise(bump, 0, 0.04, vol: 0.15, hold0: 4, hold1: 4, decay: 8);
  write('bump', bump);

  // Crumble: rocks breaking apart.
  final crumble = Buf(0.5);
  noise(crumble, 0, 0.5, vol: 0.4, hold0: 8, hold1: 30, decay: 3);
  for (var i = 0; i < 6; i++) {
    tone(crumble, i * 0.07, 0.04, 180 - i * 15.0, 90, vol: 0.15, triangle: true);
  }
  write('crumble', crumble);

  // Trap: a mocking downward "wah".
  final trap = Buf(0.32);
  tone(trap, 0, 0.14, 880, 620, vol: 0.25, duty: 0.25);
  tone(trap, 0.14, 0.18, 620, 300, vol: 0.25, duty: 0.25, vibrato: 18);
  write('trap', trap);

  // Splat: a wet, crunchy death.
  final splat = Buf(0.55);
  noise(splat, 0, 0.55, vol: 0.6, hold0: 2, hold1: 24, decay: 5);
  tone(splat, 0, 0.3, 120, 40, vol: 0.45, triangle: true);
  for (var i = 0; i < 5; i++) {
    noise(splat, 0.08 + i * 0.06, 0.03, vol: 0.25, hold0: 3, hold1: 3, decay: 4);
  }
  write('splat', splat);

  // Checkpoint: bright little arpeggio.
  final cp = Buf(0.42);
  for (final (i, n) in [72, 76, 79, 84].indexed) {
    tone(cp, i * 0.07, 0.14, midi(n), midi(n), vol: 0.22, duty: 0.125);
  }
  write('checkpoint', cp);

  // Fake finish: the victory fanfare (it sounds real; that's the joke).
  final ff = Buf(1.0);
  for (final (i, n) in [67, 72, 76, 79].indexed) {
    tone(ff, i * 0.1, 0.12, midi(n), midi(n), vol: 0.24, duty: 0.25);
  }
  tone(ff, 0.4, 0.55, midi(84), midi(84), vol: 0.24, duty: 0.25, vibrato: 6, release: 0.2);
  tone(ff, 0.4, 0.55, midi(60), midi(60), vol: 0.2, triangle: true, release: 0.2);
  write('fakeFinish', ff);

  // Level complete: longer fanfare with a bass line.
  final lc = Buf(1.6);
  for (final (i, n) in [60, 64, 67, 72, 67, 72].indexed) {
    tone(lc, i * 0.11, 0.13, midi(n + 12), midi(n + 12), vol: 0.22, duty: 0.25);
  }
  tone(lc, 0.66, 0.9, midi(88), midi(88), vol: 0.22, duty: 0.25, vibrato: 6, release: 0.3);
  tone(lc, 0.66, 0.9, midi(84), midi(84), vol: 0.14, duty: 0.5, release: 0.3);
  for (final (i, n) in [48, 55, 48, 55].indexed) {
    tone(lc, i * 0.165, 0.16, midi(n), midi(n), vol: 0.26, triangle: true);
  }
  tone(lc, 0.66, 0.9, midi(48), midi(48), vol: 0.26, triangle: true, release: 0.3);
  write('levelComplete', lc);

  // UI tap.
  final tap = Buf(0.05);
  tone(tap, 0, 0.05, 1200, 1500, vol: 0.18, duty: 0.25, release: 0.02);
  write('uiTap', tap);
}
