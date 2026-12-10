// Tiny 8-bit synth shared by make_sfx.dart and make_music.dart.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

const rate = 22050;
final _rng = math.Random(42);

/// A mono buffer of samples in -1..1.
class Buf {
  Buf(double seconds) : s = Float64List((seconds * rate).round());
  final Float64List s;
  int get length => s.length;
}

double square(double phase, {double duty = 0.5}) => (phase % 1) < duty ? 1 : -1;
double tri(double phase) => 1 - 4 * ((phase % 1) - 0.5).abs();

/// Adds a tone whose frequency moves from [f0] to [f1] (exponentially).
void tone(Buf b, double start, double dur, double f0, double f1,
    {double vol = 0.4, double duty = 0.5, bool triangle = false, double attack = 0.005, double release = 0.04, double vibrato = 0}) {
  final i0 = (start * rate).round();
  final n = (dur * rate).round();
  var phase = 0.0;
  for (var i = 0; i < n && i0 + i < b.length; i++) {
    final t = i / n;
    var f = f0 * math.pow(f1 / f0, t);
    if (vibrato > 0) f *= 1 + 0.03 * math.sin(i / rate * 2 * math.pi * vibrato);
    phase += f / rate;
    final env = math.min(1.0, i / (attack * rate)) * math.min(1.0, (n - i) / (release * rate));
    b.s[i0 + i] += (triangle ? tri(phase) : square(phase, duty: duty)) * vol * env;
  }
}

/// Adds noise; [hold] samples are held to make it crunchier (lower pitch).
void noise(Buf b, double start, double dur, {double vol = 0.4, int hold0 = 1, int hold1 = 1, double decay = 3}) {
  final i0 = (start * rate).round();
  final n = (dur * rate).round();
  var v = 0.0;
  for (var i = 0; i < n && i0 + i < b.length; i++) {
    final t = i / n;
    final hold = (hold0 + (hold1 - hold0) * t).round().clamp(1, 200);
    if (i % hold == 0) v = _rng.nextDouble() * 2 - 1;
    final env = math.exp(-decay * t) * math.min(1.0, (n - i) / (0.01 * rate));
    b.s[i0 + i] += v * vol * env;
  }
}

void writeWav(String path, Buf b) {
  final n = b.length;
  final bytes = ByteData(44 + n * 2);
  void str(int o, String s) {
    for (var i = 0; i < s.length; i++) {
      bytes.setUint8(o + i, s.codeUnitAt(i));
    }
  }

  str(0, 'RIFF');
  bytes.setUint32(4, 36 + n * 2, Endian.little);
  str(8, 'WAVE');
  str(12, 'fmt ');
  bytes.setUint32(16, 16, Endian.little);
  bytes.setUint16(20, 1, Endian.little);
  bytes.setUint16(22, 1, Endian.little);
  bytes.setUint32(24, rate, Endian.little);
  bytes.setUint32(28, rate * 2, Endian.little);
  bytes.setUint16(32, 2, Endian.little);
  bytes.setUint16(34, 16, Endian.little);
  str(36, 'data');
  bytes.setUint32(40, n * 2, Endian.little);
  for (var i = 0; i < n; i++) {
    bytes.setInt16(44 + i * 2, (b.s[i].clamp(-1.0, 1.0) * 32000).round(), Endian.little);
  }
  final f = File(path)..createSync(recursive: true);
  f.writeAsBytesSync(bytes.buffer.asUint8List());
  stdout.writeln('wrote ${f.path} (${(n / rate).toStringAsFixed(2)} s)');
}

double midi(int note) => 440 * math.pow(2, (note - 69) / 12).toDouble();
