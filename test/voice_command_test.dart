import 'dart:typed_data';

import 'package:amud/features/voice/voice_command.dart';
import 'package:amud/features/voice/voice_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('English, Hebrew and mixed command prefixes preserve target names', () {
    expect(voiceQuery('Please open שְׁמַע ישראל in Amud'), 'שמע ישראל');
    expect(voiceQuery('תפתח לי את עלינו'), 'עלינו');
    expect(voiceQuery('פתח את Shema בשחרית'), 'shema שחרית');
    expect(voiceQuery('Go to קריאת התורה'), 'קריאת התורה');
    expect(voiceQuery('פתחי לי ברכת המזון'), 'ברכת המזון');
  });

  test('services resolve by Hebrew names as well as transliterations', () {
    expect(voicePrayer(voiceQuery('פתח שחרית')), 'shacharit');
    expect(voicePrayer(voiceQuery('Open מעריב')), 'maariv');
    expect(voicePrayer('ברכת המזון'), 'birkat');
    expect(voicePrayer('קריאת שמע על המיטה'), 'bedtime');
    expect(voicePrayer('Shacharis'), 'shacharit');
    expect(voicePrayer('unrecognized prayer'), isNull);
    expect(
      voicePrayer('שמע'),
      isNull,
      reason: 'Shema needs a specific section match',
    );
  });

  test('numbers are heard in English, Hebrew and Hebrew notation', () {
    expect(voiceNumber('one hundred twenty three'), 123);
    expect(voiceNumber('עשרים ושלוש'), 23);
    expect(voiceNumber('כ״ג'), 23);
    expect(voiceNumber('banana'), isNull);
  });

  test('PCM decoding preserves signed little-endian microphone samples', () {
    final samples = voicePcmSamples(
      Uint8List.fromList([0, 128, 0, 0, 255, 127]),
    );
    expect(samples[0], -1);
    expect(samples[1], 0);
    expect(samples[2], closeTo(1, 0.0001));
    expect(voicePcmSamples(Uint8List(0)), isEmpty);
  });
}
