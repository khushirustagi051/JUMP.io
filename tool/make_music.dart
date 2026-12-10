// Composes the two looping tracks into assets/audio/music/.
//
//   dart run tool/make_music.dart
//
// Both are slow and soft: warm pads, a gentle arpeggio and a sparse melody.
// menu.wav is a calm sunset; level.wav is a little more mysterious.
import 'dart:math' as math;

import 'synth.dart';

/// A chord as MIDI notes, root first (four notes: a seventh chord).
typedef Chord = List<int>;

void song(String path, {required double bpm, required List<Chord> progression, required List<int> scale, required int seed}) {
  final beat = 60 / bpm;
  final bar = beat * 4;
  final bars = progression.length;
  final b = Buf(bar * bars);
  final rng = math.Random(seed);

  // A 4-bar melody of long notes, repeated with a small change.
  const rhythms = [
    [2.0, 1.0, 1.0],
    [3.0, 1.0],
    [1.0, 1.0, 2.0],
    [4.0],
  ];
  final phrase = <List<(double, int?)>>[];
  var idx = scale.length ~/ 2;
  for (var p = 0; p < 4; p++) {
    final notes = <(double, int?)>[];
    for (final d in rhythms[p]) {
      idx = (idx + rng.nextInt(3) - 1).clamp(0, scale.length - 1);
      notes.add((d, rng.nextDouble() < 0.25 ? null : idx));
    }
    phrase.add(notes);
  }

  for (var i = 0; i < bars; i++) {
    final t0 = i * bar;
    final chord = progression[i];

    // Pad: the chord held for the whole bar, fading in and out.
    for (final n in chord) {
      tone(b, t0, bar, midi(n), midi(n), vol: 0.07, triangle: true, attack: 0.35, release: 0.45);
    }

    // Bass: root on beats 1 and 3.
    for (var q = 0; q < 4; q += 2) {
      final n = chord[0] - 12;
      tone(b, t0 + q * beat, beat * 1.8, midi(n), midi(n), vol: 0.16, triangle: true, attack: 0.02, release: 0.3);
    }

    // Arpeggio: soft eighth notes up through the chord.
    for (var e = 0; e < 8; e++) {
      final n = chord[e % 4] + 12;
      tone(b, t0 + e * beat / 2, beat / 2 * 0.95, midi(n), midi(n), vol: 0.035, duty: 0.5, attack: 0.01, release: 0.12);
    }

    // Melody.
    var t = t0;
    for (final (k, (d, si)) in phrase[i % 4].indexed) {
      if (si != null) {
        var n = scale[si] + 12;
        if (i >= 4 && i % 4 == 3 && k == phrase[i % 4].length - 1) n += 2;
        tone(b, t, d * beat * 0.95, midi(n), midi(n), vol: 0.06, triangle: true, vibrato: 4, attack: 0.04, release: 0.25);
      }
      t += d * beat;
    }

    // A very quiet shaker on the off-beats.
    for (var q = 0; q < 4; q++) {
      noise(b, t0 + (q + 0.5) * beat, 0.03, vol: 0.012, decay: 9);
    }
  }

  // Normalise, leaving plenty of headroom.
  var peak = 0.0;
  for (final v in b.s) {
    peak = math.max(peak, v.abs());
  }
  for (var i = 0; i < b.length; i++) {
    b.s[i] = b.s[i] / peak * 0.7;
  }
  writeWav(path, b);
}

void main() {
  // Fmaj7  Em7  Dm7  Cmaj7: warm and unhurried.
  const fmaj7 = [53, 57, 60, 64], em7 = [52, 55, 59, 62], dm7 = [50, 53, 57, 60], cmaj7 = [48, 52, 55, 59];
  song(
    'assets/audio/music/menu.wav',
    bpm: 72,
    progression: [fmaj7, em7, dm7, cmaj7, fmaj7, em7, dm7, em7],
    scale: [48, 50, 52, 55, 57, 60, 62, 64, 67],
    seed: 5,
  );

  // Am7  Fmaj7  Cmaj7  G6: calm, a little wistful for the long climb.
  const am7 = [45, 48, 52, 55], fm = [41, 45, 48, 52], cm = [48, 52, 55, 59], g6 = [43, 47, 50, 52];
  song(
    'assets/audio/music/level.wav',
    bpm: 76,
    progression: [am7, fm, cm, g6, am7, fm, cm, g6],
    scale: [45, 48, 50, 52, 55, 57, 60, 62, 64],
    seed: 9,
  );
}
