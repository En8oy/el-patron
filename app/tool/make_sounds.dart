// Writes the sounds of a supervision and of an alert to assets/sounds. Run it
// from `app`:
//
//   dart run tool/make_sounds.dart
//
// The sounds are ours: they are made here from sine tones with fades, so they
// carry no licence and nothing is downloaded. The output is deterministic, and
// a test checks that the committed files are what this writes.
//
// They aim at a gym timer with some character and never harsh: soft attacks,
// a gentle decay, and a peak at 80% so that they never clip. The one of an alert
// is the exception: it insists, as an alarm clock does.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

const _rate = 44100;
const _peak = 0.8;

/// A tone of [hz] that lasts [seconds], with a short fade in and an
/// exponential fade out, of [decay]. A little of the second harmonic warms it
/// up.
List<double> _tone(
  double hz,
  double seconds, {
  double attack = 0.006,
  double warmth = 0.25,
  double decay = 4,
}) {
  final count = (seconds * _rate).round();
  return [
    for (var i = 0; i < count; i++)
      () {
        final t = i / _rate;
        final fadeIn = math.min(1.0, t / attack);
        // With 4 it reaches about 2% at the end. The last 10 ms go down to
        // nothing, so that a slower one does not end with a click either.
        final fadeOut =
            math.exp(-decay * i / count) *
            (decay < 4 ? math.min(1.0, (count - i) / (0.01 * _rate)) : 1);
        final wave =
            math.sin(2 * math.pi * hz * t) +
            warmth * math.sin(4 * math.pi * hz * t);
        return wave / (1 + warmth) * fadeIn * fadeOut;
      }(),
  ];
}

List<double> _silence(double seconds) =>
    List.filled((seconds * _rate).round(), 0);

List<double> _join(Iterable<List<double>> parts) => [
  for (final part in parts) ...part,
];

/// Samples to the bytes of a WAV file: 16-bit mono, scaled so that the highest
/// sample is [_peak] of the range.
Uint8List _wav(List<double> samples) {
  final highest = samples.fold<double>(0, (a, b) => math.max(a, b.abs()));
  final scale = _peak * 32767 / highest;
  final size = samples.length * 2;
  final bytes = ByteData(44 + size);
  void tag(int at, String text) {
    for (var i = 0; i < 4; i++) {
      bytes.setUint8(at + i, text.codeUnitAt(i));
    }
  }

  tag(0, 'RIFF');
  bytes.setUint32(4, 36 + size, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  bytes.setUint32(16, 16, Endian.little);
  bytes.setUint16(20, 1, Endian.little); // PCM
  bytes.setUint16(22, 1, Endian.little); // mono
  bytes.setUint32(24, _rate, Endian.little);
  bytes.setUint32(28, _rate * 2, Endian.little);
  bytes.setUint16(32, 2, Endian.little);
  bytes.setUint16(34, 16, Endian.little);
  tag(36, 'data');
  bytes.setUint32(40, size, Endian.little);
  for (var i = 0; i < samples.length; i++) {
    bytes.setInt16(44 + i * 2, (samples[i] * scale).round(), Endian.little);
  }
  return bytes.buffer.asUint8List();
}

/// The files of the sounds, by name without extension.
Map<String, Uint8List> buildSounds() => {
  // Short and dry: one high tick.
  'countdown': _wav(_tone(1320, 0.09, attack: 0.002, warmth: 0.1)),
  // Rising: C5, E5, G5.
  'part': _wav(
    _join([_tone(523.25, 0.12), _tone(659.25, 0.12), _tone(783.99, 0.24)]),
  ),
  // Falling and softer: G5, E5, C5, the last one longer.
  'rest': _wav(
    _join([
      _tone(783.99, 0.12, warmth: 0.1),
      _tone(587.33, 0.12, warmth: 0.1),
      _tone(392.0, 0.3, warmth: 0.1),
    ]),
  ),
  // Two low knocks.
  'insist': _wav(
    _join([
      _tone(196, 0.12, attack: 0.003, warmth: 0.6),
      _silence(0.1),
      _tone(196, 0.12, attack: 0.003, warmth: 0.6),
    ]),
  ),
  // A short happy phrase: C5 E5 G5, then a high C6 that stays.
  'finished': _wav(
    _join([
      _tone(523.25, 0.14),
      _tone(659.25, 0.14),
      _tone(783.99, 0.14),
      _silence(0.04),
      _tone(1046.5, 0.6),
    ]),
  ),
  // An alarm clock: three times four high beeps that barely decay, to be heard
  // with the volume low. It lasts almost until it comes again, 3 seconds later.
  'alert': _wav(
    _join([
      for (var time = 0; time < 3; time++) ...[
        if (time > 0) _silence(0.28),
        for (var beep = 0; beep < 4; beep++) ...[
          _tone(beep.isEven ? 1046.5 : 1318.5, 0.13, warmth: 0.5, decay: 0.5),
          if (beep < 3) _silence(0.05),
        ],
      ],
    ]),
  ),
};

void main() {
  final folder = Directory('assets/sounds')..createSync(recursive: true);
  for (final MapEntry(:key, :value) in buildSounds().entries) {
    File('${folder.path}/$key.wav').writeAsBytesSync(value);
    stdout.writeln('assets/sounds/$key.wav');
  }
}
