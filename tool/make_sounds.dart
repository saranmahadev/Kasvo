// Makes the cue sounds, so they are our own and need no licence.
// Run from the repository root: dart run tool/make_sounds.dart
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

const _rate = 44100;

/// A soft note: pitch in Hz, start and length in seconds, loudness 0 to 1.
typedef Note = (double, double, double, double);

Uint8List wav(List<Note> notes) {
  final end = notes.map((n) => n.$2 + n.$3).reduce(max);
  final samples = List<double>.filled((end * _rate).ceil(), 0);
  for (final (pitch, start, length, loud) in notes) {
    final first = (start * _rate).round();
    for (var i = 0; i < (length * _rate).round(); i++) {
      final t = i / _rate;
      // A quick rise and a bell-like fade, with no click at either end.
      final envelope =
          min(1, t / 0.008) *
          exp(-4.5 * t / length) *
          min(1, (length - t) / 0.01);
      final tone = sin(2 * pi * pitch * t) + 0.18 * sin(4 * pi * pitch * t);
      samples[first + i] += loud * envelope * tone;
    }
  }
  final data = ByteData(44 + samples.length * 2);
  void text(int at, String s) {
    for (var i = 0; i < s.length; i++) {
      data.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  text(0, 'RIFF');
  data.setUint32(4, 36 + samples.length * 2, Endian.little);
  text(8, 'WAVEfmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little);
  data.setUint16(22, 1, Endian.little);
  data.setUint32(24, _rate, Endian.little);
  data.setUint32(28, _rate * 2, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  text(36, 'data');
  data.setUint32(40, samples.length * 2, Endian.little);
  for (var i = 0; i < samples.length; i++) {
    data.setInt16(
      44 + i * 2,
      (samples[i].clamp(-1.0, 1.0) * 32767).round(),
      Endian.little,
    );
  }
  return data.buffer.asUint8List();
}

void main() {
  const c5 = 523.25, e5 = 659.25, g5 = 783.99, c6 = 1046.5;
  final sounds = <String, List<Note>>{
    // Two soft rising notes.
    'drop': [(e5, 0, 0.09, 0.22), (g5, 0.055, 0.11, 0.24)],
    // A pair that comes to rest.
    'settle': [(g5, 0, 0.12, 0.2), (c5, 0.08, 0.2, 0.22), (g5, 0.08, 0.2, 0.1)],
    // Three rising notes.
    'bloom': [(c5, 0, 0.28, 0.2), (e5, 0.12, 0.3, 0.2), (c6, 0.24, 0.38, 0.2)],
    // The drop, backwards and quieter.
    'lift': [(g5, 0, 0.07, 0.12), (e5, 0.045, 0.1, 0.1)],
  };
  for (final MapEntry(:key, :value) in sounds.entries) {
    File('android/app/src/main/res/raw/$key.wav').writeAsBytesSync(wav(value));
  }
}
