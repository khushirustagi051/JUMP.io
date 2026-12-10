// Composes the two looping chiptune tracks into assets/audio/music/.
//
//   dart run tool/make_music.dart
//
// menu.wav: warm sunset adventure. level.wav: tense, driving climb.
import 'dart:math' as math;

import 'synth.dart';

/// A chord as MIDI notes, root first.
typedef Chord = List<int>;

void song(
  String path, {
  required double bpm,
  required List<Chord> progression,
  required List<int> scale,
  required int seed,
  bool drive = false,
}) {
  final beat = 60 / bpm;
  final bar = beat * 4;
  final bars = progression.length;
  final b = Buf(bar * bars);
  final rng = math.Random(seed);

  // A 4-bar melody phrase, reused with a variation so it sticks in your head.
  const rhythms = [
    [1.0, 0.5, 0.5, 1.0, 1.0],
    [0.5, 0.5, 1.0, 0.5, 0.5, 1.0],
    [1.5, 0.5, 1.0, 1.0],
    [2.0, 1.0, 1.0],
  ];
  final phrase = <List<(double, int?)>>[];
  var idx = scale.length ~/ 2;
  for (var p = 0; p < 4; p++) {
    final r = rhythms[(p + seed) % rhythms.length];
    final notes = <(double, int?)>[];
    for (final d in r) {
      idx = (idx + rng.nextInt(5) - 2).clamp(0, scale.length - 1);
      notes.add((d, rng.nextDouble() < 0.12 ? null : idx));
    }
    phrase.add(notes);
  }

  for (var i = 0; i < bars; i++) {
    final t0 = i * bar;
    final chord = progression[i];
    final root = chord[0];

    // Bass: eighth notes on the root, with the fifth for movement.
    for (var e = 0; e < 8; e++) {
      final n = (e == 3 || e == 7) ? chord[2] - 12 : root - 12;
      tone(b, t0 + e * beat / 2, beat / 2 * 0.9, midi(n), midi(n), vol: drive ? 0.34 : 0.28, triangle: true, release: 0.02);
    }

    // Arpeggio: sixteenth notes through the chord, an octave up.
    for (var s = 0; s < 16; s++) {
      final n = chord[s % 3] + 12 + (s % 6 >= 3 ? 12 : 0);
      tone(b, t0 + s * beat / 4, beat / 4 * 0.8, midi(n), midi(n), vol: 0.06, duty: 0.125, release: 0.01);
    }

    // Melody.
    final notes = phrase[i % 4];
    var t = t0;
    for (final (k, (d, si)) in notes.indexed) {
      if (si != null) {
        var n = scale[si] + 12;
        // Variation on the second pass: the phrase ends higher.
        if (i >= 4 && i % 4 == 3 && k == notes.length - 1) n += 5;
        tone(b, t, d * beat * 0.92, midi(n), midi(n), vol: 0.13, duty: 0.25, vibrato: d >= 1 ? 5 : 0, release: 0.05);
      }
      t += d * beat;
    }

    // Drums.
    for (var q = 0; q < 4; q++) {
      final tq = t0 + q * beat;
      if (q == 0 || q == 2 || (drive && q == 3)) tone(b, tq, 0.09, 140, 45, vol: drive ? 0.45 : 0.3, triangle: true, release: 0.02);
      if (q == 1 || q == 3) noise(b, tq, 0.09, vol: drive ? 0.22 : 0.12, hold0: 2, hold1: 4, decay: 7);
      for (var h = 0; h < 2; h++) {
        noise(b, tq + h * beat / 2, 0.025, vol: drive ? 0.06 : 0.035, decay: 9);
      }
    }
  }

  // Normalise to leave a little headroom.
  var peak = 0.0;
  for (final v in b.s) {
    peak = math.max(peak, v.abs());
  }
  for (var i = 0; i < b.length; i++) {
    b.s[i] = b.s[i] / peak * 0.85;
  }
  writeWav(path, b);
}

void main() {
  // C  G  Am  F, twice: hopeful, sunset.
  const c = [60, 64, 67], g = [55, 59, 62], am = [57, 60, 64], f = [53, 57, 60];
  song(
    'assets/audio/music/menu.wav',
    bpm: 96,
    progression: [c, g, am, f, c, g, f, g],
    scale: [48, 50, 52, 55, 57, 60, 62, 64, 67, 69],
    seed: 3,
  );

  // Dm  Bb  C  A, twice: tense and driving.
  const dm = [50, 53, 57], bb = [46, 50, 53], cc = [48, 52, 55], a = [45, 49, 52];
  song(
    'assets/audio/music/level.wav',
    bpm: 132,
    progression: [dm, bb, cc, a, dm, bb, cc, a, dm, dm, bb, a],
    scale: [50, 53, 55, 57, 60, 62, 65, 67, 69],
    seed: 11,
    drive: true,
  );
}
