import 'dart:convert';
import 'dart:io';

import 'package:siddur_engine/siddur_engine.dart';
import 'package:test/test.dart';

/// Every Kaddish that has the Ten Days wording reads right both then and on
/// an ordinary day. Once Sefard's Musaf dropped "מן כל ברכתא ושירתא" for most
/// of the year, and other Kaddishim said "ולעלא מכל" all year.
void main() {
  const tenDays = 'aseretYemeiTeshuva';

  String said(CorpusSegment s, {required bool ten}) => [
        for (final p in s.parts)
          if (p.prayer &&
              !(ten && (p.when ?? '').contains('!$tenDays')) &&
              !(!ten && (p.when ?? '').replaceAll('!$tenDays', '').contains(tenDays)))
            p.text,
      ]
          .map((t) => t
              .replaceAll(RegExp('<[^>]*>'), '')
              .replaceAll('\u05be', ' ')
              .replaceAll(RegExp('[\u0591-\u05c7]'), ''))
          .join(' ')
          .replaceAll(RegExp('[^א-ת ]'), ' ')
          .replaceAll(RegExp(' +'), ' ');

  for (final nusach in ['ashkenaz', 'sefard']) {
    test('$nusach: every Kaddish has the right words in and out of the Ten Days', () {
      final corpus = Corpus.fromJson(jsonDecode(
              utf8.decode(gzip.decode(File('../../assets/corpus/$nusach.json.gz').readAsBytesSync())))
          as Map<String, Object?>);
      final wrong = <String>[];
      var seen = 0;
      for (final leaf in corpus.leaves.values) {
        for (final s in leaf.he?.segments ?? const <CorpusSegment>[]) {
          final all = s.html.replaceAll(RegExp('[\u0591-\u05c7]'), '');
          if (!all.contains('בעשי') || !all.contains('ברכתא') || !all.contains('ושירתא')) continue;
          seen++;
          final day = said(s, ten: false);
          final ten = said(s, ten: true);
          if (!RegExp('לעלא מן ?כל ברכתא ושירתא').hasMatch(day)) wrong.add('${leaf.path} ${s.ref}, ordinary day');
          if (!RegExp('לעלא ו?לעלא מכל ?ברכתא ושירתא').hasMatch(ten)) wrong.add('${leaf.path} ${s.ref}, Ten Days');
        }
      }
      expect(seen, greaterThan(15));
      expect(wrong, isEmpty);
    });
  }
}
