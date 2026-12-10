// Composes the looping music into assets/audio/music/.
//
//   dart run tool/make_music.dart
//
// menu.wav   calm sunset (title and level select)
// level.wav  Sunset Meadow: warm and unhurried
// ruins.wav  Fallen Kingdom: slower, minor, a heartbeat underneath
// depths.wav Hollow Depths: slowest and darkest, a drone, dissonance, wind
//
// The higher you climb, the deeper and more menacing it gets.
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
  double arpVol = 0.035,
  int arpEvery = 1,
  double melodyVol = 0.06,
  int melodyShift = 12,
  bool heartbeat = false,
  int? drone,
  bool wind = false,
  bool bells = false,
}) {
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
      notes.add((d, rng.nextDouble() < 0.3 ? null : idx));
    }
    phrase.add(notes);
  }

  // Drone under everything, one long note per bar so the loop is seamless.
  if (drone != null) {
    for (var i = 0; i < bars; i++) {
      for (final n in [drone, drone + 7]) {
        tone(b, i * bar, bar, midi(n), midi(n), vol: 0.09, triangle: true, attack: 0.05, release: 0.05, vibrato: 1.5);
      }
    }
  }

  for (var i = 0; i < bars; i++) {
    final t0 = i * bar;
    final chord = progression[i];

    // Pad: the chord held for the whole bar, fading in and out.
    for (final n in chord) {
      tone(b, t0, bar, midi(n), midi(n), vol: 0.07, triangle: true, attack: 0.4, release: 0.5);
    }

    // Bass: root on beats 1 and 3.
    for (var q = 0; q < 4; q += 2) {
      final n = chord[0] - 12;
      tone(b, t0 + q * beat, beat * 1.8, midi(n), midi(n), vol: 0.16, triangle: true, attack: 0.02, release: 0.3);
    }

    // Arpeggio: soft eighth notes up through the chord.
    if (arpVol > 0) {
      for (var e = 0; e < 8; e += arpEvery) {
        final n = chord[e % chord.length] + 12;
        tone(b, t0 + e * beat / 2, beat / 2 * 0.95, midi(n), midi(n), vol: arpVol, duty: 0.5, attack: 0.01, release: 0.12);
      }
    }

    // Melody.
    var t = t0;
    for (final (k, (d, si)) in phrase[i % 4].indexed) {
      if (si != null) {
        var n = scale[si] + melodyShift;
        if (i >= 4 && i % 4 == 3 && k == phrase[i % 4].length - 1) n += 1;
        tone(b, t, d * beat * 0.95, midi(n), midi(n), vol: melodyVol, triangle: true, vibrato: 4, attack: 0.05, release: 0.3);
      }
      t += d * beat;
    }

    // Heartbeat: a low lub-dub at the start of each bar.
    if (heartbeat) {
      tone(b, t0, 0.14, 70, 38, vol: 0.32, triangle: true, release: 0.05);
      tone(b, t0 + 0.24, 0.12, 62, 34, vol: 0.22, triangle: true, release: 0.05);
    }

    // A distant bell on the last beat of every other bar.
    if (bells && i.isOdd) {
      final n = chord[1] + 24;
      tone(b, t0 + 3 * beat, beat * 1.2, midi(n), midi(n), vol: 0.03, duty: 0.125, attack: 0.002, release: 0.6);
      tone(b, t0 + 3 * beat, beat * 1.2, midi(n) * 1.007, midi(n) * 1.007, vol: 0.02, duty: 0.125, attack: 0.002, release: 0.6);
    }

    // Wind: a slow swell of soft low noise.
    if (wind) noise(b, t0, bar, vol: 0.03, hold0: 30, hold1: 60, decay: 0.8);

    if (!heartbeat && drone == null) {
      // A very quiet shaker on the off-beats (calm tracks only).
      for (var q = 0; q < 4; q++) {
        noise(b, t0 + (q + 0.5) * beat, 0.03, vol: 0.012, decay: 9);
      }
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

  // Meadow. Am7  Fmaj7  Cmaj7  G6: calm, a little wistful.
  const am7 = [45, 48, 52, 55], fm = [41, 45, 48, 52], cm = [48, 52, 55, 59], g6 = [43, 47, 50, 52];
  song(
    'assets/audio/music/level.wav',
    bpm: 76,
    progression: [am7, fm, cm, g6, am7, fm, cm, g6],
    scale: [45, 48, 50, 52, 55, 57, 60, 62, 64],
    seed: 9,
  );

  // Ruins. Dm  Bb  Gm  A (harmonic minor): slower, lower, a heartbeat.
  const dm = [50, 53, 57, 62], bb = [46, 50, 53, 58], gm = [43, 46, 50, 55], a = [45, 49, 52, 57];
  song(
    'assets/audio/music/ruins.wav',
    bpm: 64,
    progression: [dm, bb, gm, a, dm, bb, gm, a],
    scale: [38, 40, 41, 43, 45, 46, 49, 50, 53],
    seed: 21,
    arpVol: 0.025,
    arpEvery: 2,
    melodyVol: 0.05,
    heartbeat: true,
    bells: true,
  );

  // Depths. A drone on D, with Dm, Eb, Dm, C#dim on top (Phrygian, tritones).
  const dmLow = [50, 53, 57], eb = [51, 55, 58], dm2 = [50, 53, 57, 60], cdim = [49, 52, 55, 58];
  song(
    'assets/audio/music/depths.wav',
    bpm: 54,
    progression: [dmLow, eb, dm2, cdim, dmLow, eb, cdim, eb],
    scale: [50, 51, 53, 55, 56, 58, 60, 62],
    seed: 33,
    arpVol: 0,
    melodyVol: 0.045,
    melodyShift: 12,
    heartbeat: true,
    drone: 38,
    wind: true,
    bells: true,
  );
}
