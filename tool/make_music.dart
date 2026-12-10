// Composes JUMP's ambient music into assets/audio/music/.
//
//   dart run tool/make_music.dart
//
// Modern and atmospheric: soft piano, warm pads, wind and reverb, looping
// seamlessly. It darkens as you climb:
//   menu.wav    calm and hopeful
//   level.wav   Fallen Kingdom: warm, melancholic
//   ruins.wav   Blue Ruins: colder, slower, distant bells
//   depths.wav  Hollow Depths: a low drone, a heartbeat, dread
import 'dart:math' as math;

import 'sound.dart';

class Track {
  const Track({
    required this.bpm,
    required this.chords,
    required this.seed,
    this.padCutoff = 1400,
    this.padGain = 0.07,
    this.arp = const [0, 2, 1, 3, 2, 1],
    this.arpEvery = 1.0,
    this.arpOctave = 12,
    this.melody = true,
    this.wind = 0.0,
    this.bells = false,
    this.heartbeat = false,
    this.drone,
    this.wet = 0.4,
  });

  final double bpm;

  /// One chord per bar, as MIDI notes, root first.
  final List<List<int>> chords;
  final int seed;
  final double padCutoff, padGain;

  /// Which chord tones the piano picks, in order.
  final List<int> arp;

  /// Beats between piano notes.
  final double arpEvery;
  final int arpOctave;
  final bool melody;
  final double wind;
  final bool bells, heartbeat;
  final int? drone;
  final double wet;
}

void compose(String path, Track t) {
  final beat = 60 / t.bpm, bar = beat * 4;
  final loop = bar * t.chords.length;
  final rng = math.Random(t.seed);
  final dry = Buf(loop + 3);

  for (var i = 0; i < t.chords.length; i++) {
    final chord = t.chords[i];
    final t0 = i * bar;

    // Warm pad under each bar, overlapping the next a little.
    dry.mix(pad([for (final n in chord) midi(n)], bar + beat, gain: t.padGain, cutoff: t.padCutoff, attack: 0.35), t0);

    // Soft bass note.
    dry.mix(pluck(midi(chord[0] - 12), bar, gain: 0.22, soft: 0.4), t0);

    // Piano arpeggio, with a little human timing.
    var k = 0;
    for (var b = 0.0; b < 4 - 0.01; b += t.arpEvery) {
      final n = chord[t.arp[k % t.arp.length] % chord.length] + t.arpOctave;
      final jitter = (rng.nextDouble() - 0.5) * 0.02;
      final vel = 0.11 + rng.nextDouble() * 0.05;
      dry.mix(pluck(midi(n), 2.2, gain: vel), t0 + b * beat + jitter);
      k++;
    }

    // An occasional melody note, high and sparse.
    if (t.melody && rng.nextDouble() < 0.7) {
      final n = chord[rng.nextInt(chord.length)] + t.arpOctave + 12;
      dry.mix(pluck(midi(n), 3, gain: 0.1, soft: 0.7), t0 + beat * (rng.nextBool() ? 1.5 : 2.5));
    }

    if (t.bells && i.isOdd) {
      dry.mix(bell(midi(chord[1] + 24), 3, gain: 0.05, bright: 0.5), t0 + beat * 3);
    }

    if (t.heartbeat) {
      dry.mix(sine(0.25, 62, 38, env: perc(0.02, 7), gain: 0.35), t0);
      dry.mix(sine(0.22, 55, 34, env: perc(0.02, 7), gain: 0.25), t0 + 0.28);
    }
  }

  // A drone under everything.
  final droneNote = t.drone;
  if (droneNote != null) {
    dry.mix(pad([midi(droneNote), midi(droneNote + 7)], loop, gain: 0.08, cutoff: 500, attack: 0.02), 0);
  }

  // Wind: slow swells of band-passed noise.
  if (t.wind > 0) {
    dry.mix(
      noise(loop, cutoff: (x) => 500 + 400 * math.sin(x * math.pi * 6), q: 1.2,
          env: (x) => 0.5 + 0.5 * math.sin(x * math.pi * 4 - 1), gain: t.wind),
      0,
    );
  }

  final wet = reverb(dry, wet: t.wet, room: 0.86, damp: 0.4, tail: 3);
  final out = foldLoop(wet, loop);
  normalize(out, 0.7);
  writeWav(path, out);
}

void main() {
  // Menu: Dmaj7  Bm7  Gmaj7  Asus4 - calm and hopeful.
  compose('assets/audio/music/menu.wav', const Track(
    bpm: 68,
    seed: 2,
    chords: [
      [62, 66, 69, 73], [59, 62, 66, 69], [55, 59, 62, 66], [57, 62, 64, 69],
      [62, 66, 69, 73], [59, 62, 66, 69], [55, 59, 62, 66], [57, 61, 64, 69],
    ],
    padCutoff: 1600,
  ));

  // Fallen Kingdom: Bm  G  D  A - warm and melancholic.
  compose('assets/audio/music/level.wav', const Track(
    bpm: 70,
    seed: 4,
    chords: [
      [59, 62, 66], [55, 59, 62, 66], [62, 66, 69], [57, 61, 64, 69],
      [59, 62, 66], [55, 59, 62, 66], [50, 57, 62, 66], [57, 61, 64],
    ],
    wind: 0.04,
  ));

  // Blue Ruins: Em  Cmaj7  Am  B - colder, slower, sparse, distant bells.
  compose('assets/audio/music/ruins.wav', const Track(
    bpm: 60,
    seed: 8,
    chords: [
      [52, 55, 59, 66], [48, 52, 55, 59], [45, 48, 52, 59], [47, 51, 54, 57],
      [52, 55, 59, 66], [48, 52, 55, 59], [45, 48, 52, 55], [47, 51, 54],
    ],
    padCutoff: 1000,
    arp: [0, 2, 3, 1],
    arpEvery: 2,
    wind: 0.07,
    bells: true,
    wet: 0.5,
  ));

  // Hollow Depths: drone on D; Dm(add9)  Eb  Dm  C#dim - dread.
  compose('assets/audio/music/depths.wav', const Track(
    bpm: 52,
    seed: 12,
    chords: [
      [50, 53, 57, 64], [51, 55, 58], [50, 53, 57, 60], [49, 52, 55, 58],
      [50, 53, 57, 64], [51, 55, 58, 62], [49, 52, 55, 58], [51, 55, 58],
    ],
    padCutoff: 700,
    padGain: 0.08,
    arp: [3, 0, 2],
    arpEvery: 2,
    arpOctave: 0,
    melody: false,
    wind: 0.1,
    bells: true,
    heartbeat: true,
    drone: 38,
    wet: 0.55,
  ));
}
