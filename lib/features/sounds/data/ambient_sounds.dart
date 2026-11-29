import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Ambient loops are synthesized (filtered noise plus random events) into
/// 16-second seamless WAV files on first use. No audio assets are bundled.
class AmbientSounds {
  AmbientSounds._();

  static const ids = [
    'rain',
    'thunder',
    'forest',
    'ocean',
    'fire',
    'white',
    'library',
  ];

  static Future<String?> ensureFile(String id) async {
    if (!ids.contains(id)) return null;
    final dir = await getApplicationSupportDirectory();
    final path = p.join(dir.path, 'ambient_v1_$id.wav');
    final file = File(path);
    if (!await file.exists()) {
      final bytes = await compute(renderAmbient, id);
      final tmp = File('$path.tmp');
      await tmp.writeAsBytes(bytes, flush: true);
      await tmp.rename(path);
    }
    return path;
  }
}

class _LP {
  _LP(double cutoff, int rate)
      : a = 1 - math.exp(-2 * math.pi * cutoff / rate);

  final double a;
  double y = 0;

  double step(double x) {
    y += a * (x - y);
    return y;
  }
}

double _tanh(double x) {
  final e = math.exp(2 * x);
  return (e - 1) / (e + 1);
}

double _soft(double v) {
  final a = v.abs();
  if (a < 0.6) return v;
  final s = 0.6 + 0.4 * _tanh((a - 0.6) / 0.4);
  return v < 0 ? -s : s;
}

void _rain(Float64List x, math.Random rnd, int rate, double level) {
  final hi = _LP(7000, rate);
  final lo = _LP(900, rate);
  var drop = 0.0;
  for (var i = 0; i < x.length; i++) {
    final w = rnd.nextDouble() * 2 - 1;
    final hiss = hi.step(w) - lo.step(w);
    if (rnd.nextDouble() < 45 / rate) drop = 0.3 + 0.6 * rnd.nextDouble();
    drop *= 0.994;
    x[i] += level *
        (hiss * 0.5 + drop * (rnd.nextDouble() * 2 - 1) * 0.3);
  }
}

void _chirp(Float64List x, int start, double f0, double f1, int len,
    double amp, int rate) {
  var phase = 0.0;
  for (var j = 0; j < len; j++) {
    final idx = start + j;
    if (idx < 0 || idx >= x.length) continue;
    final u = j / len;
    final f = f0 + (f1 - f0) * u;
    phase += 2 * math.pi * f / rate;
    x[idx] += amp * math.sin(phase) * math.sin(math.pi * u);
  }
}

/// Top-level so it can run in an isolate through compute().
Uint8List renderAmbient(String id) {
  const rate = 22050;
  const n = rate * 16;
  const fade = rate;
  const total = n + fade;
  final rnd = math.Random(
      id.codeUnits.fold<int>(17, (a, c) => (a * 31 + c) & 0x7fffffff));
  double noise() => rnd.nextDouble() * 2 - 1;
  final x = Float64List(total);

  switch (id) {
    case 'white':
      for (var i = 0; i < total; i++) {
        x[i] = noise() * 0.3;
      }
    case 'rain':
      _rain(x, rnd, rate, 1.0);
    case 'thunder':
      _rain(x, rnd, rate, 0.6);
      final lp = _LP(110, rate);
      final lp2 = _LP(300, rate);
      final events = [1.0 + 3.0 * rnd.nextDouble(), 5.5 + 4.5 * rnd.nextDouble()];
      for (var i = 0; i < total; i++) {
        final w = noise();
        final rumble = lp.step(w) * 5 + lp2.step(w) * 1.2;
        var env = 0.0;
        final t = i / rate;
        for (final e in events) {
          final s = t - e;
          if (s >= 0) {
            env += s < 0.3 ? s / 0.3 : math.exp(-(s - 0.3) / 1.8);
          }
        }
        x[i] += rumble * env * 0.9;
      }
    case 'forest':
      final wind = _LP(450, rate);
      for (var i = 0; i < total; i++) {
        final t = i / rate;
        final mod = 0.55 + 0.45 * math.sin(2 * math.pi * t / 8 + 1.0);
        x[i] = wind.step(noise()) * 1.6 * mod;
      }
      for (var k = 0; k < 8; k++) {
        final at = ((0.8 + k * 1.8 + rnd.nextDouble() * 0.9) * rate).round();
        final f0 = 2200 + rnd.nextDouble() * 1800;
        final notes = 2 + rnd.nextInt(3);
        for (var j = 0; j < notes; j++) {
          _chirp(x, at + j * (0.2 * rate).round(), f0 * (1 + 0.1 * j),
              f0 * (1.25 + 0.1 * j), (0.15 * rate).round(), 0.10, rate);
        }
      }
    case 'ocean':
      final lp1 = _LP(500, rate);
      final lp2 = _LP(500, rate);
      final hf = _LP(3000, rate);
      final hf2 = _LP(1200, rate);
      for (var i = 0; i < total; i++) {
        final t = i / rate;
        final s = 0.5 + 0.5 * math.sin(2 * math.pi * t / 8 - math.pi / 2);
        final wave = 0.12 + 0.88 * s * s;
        final w = noise();
        final low = lp2.step(lp1.step(w));
        final foam = hf.step(w) - hf2.step(w);
        x[i] = low * 7 * wave + foam * 0.35 * s * s * s;
      }
    case 'fire':
      final lp = _LP(220, rate);
      var crack = 0.0;
      for (var i = 0; i < total; i++) {
        final t = i / rate;
        final flick = 0.75 + 0.25 * math.sin(2 * math.pi * t / 4);
        if (rnd.nextDouble() < 16 / rate) {
          final r = rnd.nextDouble();
          crack = 0.15 + 0.85 * r * r;
        }
        crack *= 0.985;
        x[i] = lp.step(noise()) * 3 * flick + crack * noise() * 0.6;
      }
    case 'library':
      final lp = _LP(260, rate);
      final hiss = _LP(2500, rate);
      final pg1 = _LP(5000, rate);
      final pg2 = _LP(1500, rate);
      final pages = [1.5 + 4.0 * rnd.nextDouble(), 8.0 + 5.0 * rnd.nextDouble()];
      var tick = 0.0;
      for (var i = 0; i < total; i++) {
        final w = noise();
        if (i % rate == 0) tick = 0.5;
        tick *= 0.97;
        var env = 0.0;
        final t = i / rate;
        for (final pe in pages) {
          final s = t - pe;
          if (s >= 0 && s < 0.6) env += math.sin(math.pi * s / 0.6) * 0.5;
        }
        x[i] = lp.step(w) * 1.2 +
            hiss.step(w) * 0.03 +
            tick * noise() * 0.12 +
            (pg1.step(w) - pg2.step(w)) * env * 0.5;
      }
  }

  // Equal-power crossfade of the tail into the head makes the loop seamless.
  final bytes = ByteData(44 + n * 2);
  void str(int offset, String s) {
    for (var i = 0; i < s.length; i++) {
      bytes.setUint8(offset + i, s.codeUnitAt(i));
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
    double v;
    if (i < fade) {
      final t = i / fade;
      v = x[i] * math.sqrt(t) + x[n + i] * math.sqrt(1 - t);
    } else {
      v = x[i];
    }
    final s = (_soft(v) * 0.9 * 32767).round().clamp(-32768, 32767);
    bytes.setInt16(44 + i * 2, s, Endian.little);
  }
  return bytes.buffer.asUint8List();
}
