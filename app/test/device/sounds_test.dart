import 'dart:io';
import 'dart:typed_data';

import 'package:el_patron/device/supervision_device.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/make_sounds.dart';

/// The name of the file of each cue, in assets/sounds.
String fileOf(Cue cue) => switch (cue) {
  Cue.countdown => 'countdown',
  Cue.partStarts => 'part',
  Cue.restStarts => 'rest',
  Cue.insists => 'insist',
  Cue.finished => 'finished',
  Cue.alert => 'alert',
};

void main() {
  test('every cue has a sound, and the generator knows it', () {
    final names = {for (final cue in Cue.values) fileOf(cue)};
    expect(buildSounds().keys.toSet(), names);
  });

  for (final cue in Cue.values) {
    test('${cue.name} is a 16-bit mono WAV at 44,100 Hz, peak at 80%', () {
      final bytes = File('assets/sounds/${fileOf(cue)}.wav').readAsBytesSync();
      final data = ByteData.sublistView(bytes);
      String tag(int at) => String.fromCharCodes(bytes.sublist(at, at + 4));

      expect(tag(0), 'RIFF');
      expect(tag(8), 'WAVE');
      expect(tag(12), 'fmt ');
      expect(data.getUint16(20, Endian.little), 1, reason: 'PCM');
      expect(data.getUint16(22, Endian.little), 1, reason: 'mono');
      expect(data.getUint32(24, Endian.little), 44100);
      expect(data.getUint16(34, Endian.little), 16);
      expect(tag(36), 'data');
      final size = data.getUint32(40, Endian.little);
      expect(bytes.length, 44 + size);
      expect(data.getUint32(4, Endian.little), 36 + size);

      final samples = size ~/ 2;
      final seconds = samples / 44100;
      expect(seconds, greaterThan(0.05));
      // The one of an alert almost fills the 3 seconds until it comes again.
      expect(
        seconds,
        cue == Cue.alert
            ? inInclusiveRange(2.5, 2.9)
            : lessThan(cue == Cue.finished ? 2 : 1),
      );

      var peak = 0;
      for (var i = 0; i < samples; i++) {
        final sample = data.getInt16(44 + i * 2, Endian.little).abs();
        if (sample > peak) peak = sample;
      }
      expect(peak, closeTo(0.8 * 32767, 1));
    });
  }

  test('the sounds are different from each other', () {
    final sounds = buildSounds().values.map(String.fromCharCodes).toSet();
    expect(sounds, hasLength(Cue.values.length));
  });

  test('the generator gives the same bytes each time, and the files', () {
    final first = buildSounds();
    final second = buildSounds();
    for (final MapEntry(:key, :value) in first.entries) {
      expect(second[key], value);
      expect(File('assets/sounds/$key.wav').readAsBytesSync(), value);
    }
  });
}
