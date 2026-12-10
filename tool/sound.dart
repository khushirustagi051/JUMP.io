// A small sound engine for JUMP's modern sound design: filtered noise for
// whooshes and impacts, resonant filters, piano-like plucks, detuned pads,
// bells and a reverb. Used by make_sfx.dart and make_music.dart.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

const int rate = 32000;
final math.Random _rng = math.Random(7);

double midi(num note) => 440 * math.pow(2, (note - 69) / 12).toDouble();

/// A mono buffer of samples in -1..1.
class Buf {
  Buf(double seconds) : s = Float64List((seconds * rate).round());
  final Float64List s;
  int get length => s.length;
  double get seconds => length / rate;

  void add(int i, double v) {
    if (i >= 0 && i < length) s[i] += v;
  }

  /// Mixes [other] into this buffer at [at] seconds.
  void mix(Buf other, double at, {double gain = 1}) {
    final o = (at * rate).round();
    for (var i = 0; i < other.length; i++) {
      add(o + i, other.s[i] * gain);
    }
  }
}

/// State-variable filter (Chamberlin). Cutoff in Hz, q ~ 0.5 (soft) to 10.
class Svf {
  double _low = 0, _band = 0;

  /// Returns (low, band, high) for one sample.
  (double, double, double) step(double x, double cutoff, double q) {
    final f = 2 * math.sin(math.pi * math.min(cutoff, rate / 6) / rate);
    final damp = 1 / q;
    _low += f * _band;
    final high = x - _low - damp * _band;
    _band += f * high;
    return (_low, _band, high);
  }
}

/// Noise through a filter whose cutoff and level follow curves over [dur].
/// [mode]: 'low', 'band' or 'high'.
Buf noise(double dur, {required double Function(double t) cutoff, double q = 0.8, String mode = 'band',
    required double Function(double t) env, double gain = 1}) {
  final b = Buf(dur);
  final f = Svf();
  for (var i = 0; i < b.length; i++) {
    final t = i / b.length;
    final (lo, bp, hi) = f.step(_rng.nextDouble() * 2 - 1, cutoff(t), q);
    final v = mode == 'low' ? lo : (mode == 'high' ? hi : bp);
    b.s[i] = v * env(t) * gain;
  }
  return b;
}

/// A sine whose pitch glides from f0 to f1 (exponentially).
Buf sine(double dur, double f0, double f1, {required double Function(double t) env, double gain = 1}) {
  final b = Buf(dur);
  var ph = 0.0;
  for (var i = 0; i < b.length; i++) {
    final t = i / b.length;
    ph += f0 * math.pow(f1 / f0, t) / rate;
    b.s[i] = math.sin(2 * math.pi * ph) * env(t) * gain;
  }
  return b;
}

/// Envelope helpers (t is 0..1 over the sound).
double Function(double) perc(double attack, double curve) =>
    (t) => t < attack ? t / attack : math.exp(-curve * (t - attack));
double Function(double) swell(double peak) => (t) => t < peak ? math.pow(t / peak, 2).toDouble() : math.pow((1 - t) / (1 - peak), 1.5).toDouble();

/// A bell or chime: inharmonic sine partials with their own decays.
Buf bell(double freq, double dur, {double gain = 0.3, double bright = 1}) {
  final b = Buf(dur);
  const partials = [(1.0, 1.0, 1.0), (2.01, 0.5, 1.6), (2.98, 0.28, 2.4), (4.07, 0.16, 3.4), (5.43, 0.08, 4.6)];
  for (final (mul, amp, fade) in partials) {
    final f = freq * mul;
    if (f > rate / 2.2) continue;
    for (var i = 0; i < b.length; i++) {
      final t = i / rate;
      final a = math.min(1.0, t / 0.004) * math.exp(-t * fade * 3 / dur * 1.6);
      b.s[i] += math.sin(2 * math.pi * f * t) * amp * a * gain * (mul > 1 ? bright : 1);
    }
  }
  return b;
}

/// A soft piano-like pluck: harmonic partials (slightly stretched), the
/// upper ones dying faster, and a felt-hammer thump.
Buf pluck(double freq, double dur, {double gain = 0.25, double soft = 1}) {
  final b = Buf(dur);
  for (var k = 1; k <= 6; k++) {
    final f = freq * k * (1 + 0.0006 * k * k);
    if (f > rate / 2.2) break;
    final amp = math.pow(0.52, k - 1) * (k == 1 ? 1 : soft);
    final decay = 1.6 + k * 1.1;
    for (var i = 0; i < b.length; i++) {
      final t = i / rate;
      final a = math.min(1.0, t / 0.006) * math.exp(-t * decay / (dur * 0.6));
      b.s[i] += math.sin(2 * math.pi * f * t) * amp * a * gain;
    }
  }
  b.mix(noise(0.03, cutoff: (_) => freq * 3, q: 0.7, mode: 'low', env: perc(0.05, 9), gain: gain * 0.15), 0);
  return b;
}

/// A warm pad: two detuned saws per note through a slowly opening low-pass.
Buf pad(List<double> freqs, double dur, {double gain = 0.08, double cutoff = 1400, double attack = 0.3}) {
  final b = Buf(dur);
  for (final f in freqs) {
    for (final det in [-0.0035, 0.0035]) {
      final filt = Svf();
      var ph = _rng.nextDouble();
      final ff = f * (1 + det);
      for (var i = 0; i < b.length; i++) {
        final t = i / b.length;
        ph += ff / rate;
        final saw = 2 * (ph - ph.floorToDouble()) - 1;
        final c = cutoff * (0.7 + 0.3 * math.sin(math.pi * t));
        final (lo, _, _) = filt.step(saw, c, 0.7);
        final env = t < attack ? t / attack : (t > 1 - attack ? (1 - t) / attack : 1.0);
        b.s[i] += lo * env * gain;
      }
    }
  }
  return b;
}

/// Schroeder reverb; returns a new buffer [tail] seconds longer.
Buf reverb(Buf dry, {double wet = 0.3, double room = 0.84, double damp = 0.35, double tail = 2.5}) {
  final out = Buf(dry.seconds + tail);
  for (var i = 0; i < dry.length; i++) {
    out.s[i] = dry.s[i];
  }
  final combs = [1557, 1617, 1491, 1422].map((d) => (d * rate / 44100).round()).toList();
  final allp = [225, 556].map((d) => (d * rate / 44100).round()).toList();
  final acc = Float64List(out.length);
  for (final d in combs) {
    final buf = Float64List(d);
    var idx = 0;
    var lp = 0.0;
    for (var i = 0; i < out.length; i++) {
      final x = i < dry.length ? dry.s[i] : 0.0;
      final y = buf[idx];
      lp = y * (1 - damp) + lp * damp;
      buf[idx] = x + lp * room;
      idx = (idx + 1) % d;
      acc[i] += y;
    }
  }
  for (final d in allp) {
    final buf = Float64List(d);
    var idx = 0;
    for (var i = 0; i < out.length; i++) {
      final x = acc[i];
      final y = buf[idx];
      buf[idx] = x + y * 0.5;
      acc[i] = y - x * 0.5;
      idx = (idx + 1) % d;
    }
  }
  for (var i = 0; i < out.length; i++) {
    out.s[i] = out.s[i] * (1 - wet * 0.5) + acc[i] * wet * 0.25;
  }
  return out;
}

/// Folds everything past [loopSeconds] back onto the start, so a loop's
/// reverb tails carry over seamlessly.
Buf foldLoop(Buf b, double loopSeconds) {
  final n = (loopSeconds * rate).round();
  final out = Buf(loopSeconds);
  for (var i = 0; i < b.length; i++) {
    out.s[i % n] += b.s[i];
  }
  return out;
}

void normalize(Buf b, double peak) {
  var m = 0.0;
  for (final v in b.s) {
    m = math.max(m, v.abs());
  }
  if (m == 0) return;
  for (var i = 0; i < b.length; i++) {
    b.s[i] = b.s[i] / m * peak;
  }
}

/// Short fades at both ends (no clicks).
void fadeEnds(Buf b, {double fadeIn = 0.002, double fadeOut = 0.02}) {
  final a = (fadeIn * rate).round(), z = (fadeOut * rate).round();
  for (var i = 0; i < a && i < b.length; i++) {
    b.s[i] *= i / a;
  }
  for (var i = 0; i < z && i < b.length; i++) {
    b.s[b.length - 1 - i] *= i / z;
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
  stdout.writeln('wrote $path (${b.seconds.toStringAsFixed(2)} s)');
}
