import 'package:amud/core/search.dart';
import 'package:amud/features/gemara/gemara_home_screen.dart' show parseDafQuery;
import 'package:amud/features/search/prayer_names.dart';
import 'package:amud/features/search/search_sources.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  int? score(String q, List<String> texts) => SearchQuery(q).score(texts);

  test('ranks starts-with, then word starts, then anywhere', () {
    expect(score('shema', ['Shema before sleep']), 0);
    expect(score('sleep', ['Shema before sleep']), 1);
    expect(score('leep', ['Shema before sleep']), 2);
    expect(score('xyz', ['Shema before sleep']), isNull);
  });

  test('every word must match, in any order', () {
    expect(score('hamazon birkat', ['Birkat HaMazon']), 1);
    expect(score('mazon birkat', ['Birkat HaMazon']), 2);
    expect(score('mazon kiddush', ['Birkat HaMazon']), isNull);
  });

  test('transliterations find each other', () {
    expect(score('shacharis', ['Shacharit']), 3);
    expect(score('birchas hamazon', ['Birkat HaMazon']), 3);
    expect(score('sukkos', ['Sukkot']), 3);
    expect(score('tsitsis', ['Tzitzit']), 3);
    expect(score('shabos', ['Shabbat']), 3);
  });

  test('Hebrew ignores nikud and punctuation', () {
    expect(score('שמע', ['קְרִיאַת שְׁמַע']), 1);
    expect(score('ברכת המזון', ['בִּרְכַּת הַמָּזוֹן']), 0);
    expect(score("ק״ש", ['ק"ש שעל המיטה']), 0);
  });

  test('transliteration guesses stay at word starts', () {
    expect(score('minyan', ['Praying with a minyan']), 1);
    expect(score('minyan', ['Zmanim']), isNull);
    expect(score('minyan', ['18 minutes before sunset']), isNull);
    expect(score('minyan', ['Customs (minhagim)']), isNull);
    expect(score('shema', ['sofZmanShma']), isNull);
  });

  test('tiny queries do not match everything', () {
    expect(score('a', ['Maariv']), 2);
    expect(score('a', ['Shema']), 2);
    expect(score('a', ['Mincha']), 2);
    expect(score('o', ['Mincha']), isNull);
  });

  test('empty query matches, snippet index ignores nikud', () {
    expect(SearchQuery('  ').isEmpty, isTrue);
    // Counted in the text as shown, marks included.
    expect(SearchQuery('שמע').indexIn('קְרִיאַת שְׁמַע'), 9);
    expect(SearchQuery('shema').indexIn('Keriat Shema'), 7);
  });

  test('transliterations find the Hebrew title', () {
    expect(score('hataros nedarim', ['Annulment of Vows', 'סדר התרת נדרים']), 3);
    expect(score('hatarat nedarim', ['סדר התרת נדרים']), 3);
    expect(score('kriat shema al hamita', ['קריאת שמע על המטה']), 3);
    expect(score('tefilas haderech', ['תפילת הדרך']), 3);
    expect(score('birchas hamazon', ['ברכת המזון']), 3);
    expect(score('shema', ['ברכת המזון']), isNull);
  });

  test('Hebrew spelled with or without vowel letters', () {
    expect(score('תפילת הדרך', ['תפלת הדרך']), 3);
  });

  test('apostrophes are dropped, not word breaks', () {
    expect(score('maariv', ["Ma'ariv for Weekdays"]), 0);
    expect(score('shmoneh esrei', ['Shemoneh Esrei']), 3);
  });

  test('one typo in a longer word', () {
    expect(score('havdallah', ['Havdalah']), anyOf(3, 4));
    expect(score('kidush levana', ['Kiddush Levanah']), anyOf(3, 4));
    expect(score('havdakah', ['Havdalah']), 4);
    expect(score('yizkr', ['Yizkor']), 3, reason: 'only a vowel missing');
  });

  test('two typos in a long word', () {
    expect(score('yishtabahc', ['Yishtabach']), isNotNull);
    expect(score('shacharti', ['Shacharit']), isNotNull);
  });

  test('a final h is silent against the Hebrew too', () {
    expect(score('kiddush levanah', ['קידוש לבנה']), 3);
    expect(score('megillah', ['מגילה']), 3);
  });

  test('ש may be a sin, ו a consonant', () {
    expect(score('sim sholom', ['שים שלום']), 3);
    expect(score('yisroel', ['ישראל']), 3);
    expect(score('mitzvah', ['מצוה']), 3);
    expect(score('dovid', ['דוד']), 3);
    expect(score('teves', ['שבת']), isNull, reason: 'a sin is an s, never a t');
  });

  test('Ashkenazi construct, prefixes and words run together', () {
    const asara = ["Selichot for Asara B'Tevet", 'סליחות לעשרה בטבת'];
    expect(score('aseres bteves', asara), 3);
    expect(score('asara b teves', asara), 3);
    expect(score('aseres bteves', ['עשרה בטבת']), 3);
    expect(score('silchah', asara), 3);
    expect(score('slichos', asara), 3);
    expect(score('ledovid', ['לדוד']), 3);
    expect(score('tishabav', ["Tisha B'Av"]), 3);
  });

  test('loose spellings people type', () {
    expect(score('marriv', ["Ma'ariv"]), isNotNull);
    expect(score('sim sholam', ['Sim Shalom']), 3);
    expect(score('sholim rav', ['Shalom Rav']), 3);
    expect(score('nusuch', ['Nusach Sefard']), 3);
    expect(score('psukey dzimra', ["Pesukei D'Zimra"]), 3);
    expect(score('rosh hashono', ['Rosh Hashanah']), 3);
  });

  test('loose matching stays loose only where it should', () {
    expect(score('maariv', ['Mincha']), isNull);
    expect(score('slichos', ['Shacharit']), isNull);
    expect(score('mussaf', ['Mishnah']), isNull);
    expect(score('shema', ['השמים']), isNull);
    expect(score('bentching', ['Blessing']), isNull);
    expect(score('shema', ['שמות']), isNull);
    expect(score('ashrei', ['שירת הים']), isNull);
    expect(score('amida', ['Middot']), isNull);
    expect(score('tehillim', ['Tefillin']), isNull);
    expect(score('aseres', ['Torah']), isNull, reason: 'an s for a tav never starts a word');
  });

  test('a section has the other names it is known by', () {
    expect(prayerNamesFor('Tzafun', 'צפון').names, contains('Afikoman'));
    expect(score('afikoman', ['Tzafun', 'צפון', ...prayerNamesFor('Tzafun', 'צפון').names]), 0);
  });

  test('a daf or perek by number, however the name is spelled', () {
    String refs(String q) => [for (final r in studyRefs(q)) '${r.book.id} ${r.unit}'].join(', ');
    expect(refs('Berachos 2a'), contains('Berakhot 2a'));
    expect(refs('shabbos 31b'), contains('Shabbat 31b'));
    expect(refs('ברכות ב:'), contains('Berakhot 2b'));
    expect(refs('Kesubos 10'), contains('Ketubot 10a'));
    expect(refs('avos 3'), contains('Pirkei Avot 3'));
    // Bava Kamma, not a daf of a Bava.
    expect(studyRefs('בבא קמא'), isEmpty);
    expect(studyRefs('Berachos 200'), isEmpty);
  });

  test('the Gemara page box takes other spellings', () {
    final p = parseDafQuery('Berachos 5b');
    expect((p?.tractate, p?.amud), ('Berakhot', '5b'));
    expect(parseDafQuery('Bava Basra 2')?.tractate, 'Bava Batra');
  });

  testWidgets('the group with the best match comes first', (tester) async {
    SearchHit hit(String title, int score) => SearchHit(icon: Icons.abc, title: title, score: score, open: (_) {});
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SearchResults(query: 'bris', groups: [
          ('Mine', [hit('Verses of praise', 3)]),
          ('Others', [hit('Brit Mila', 0)]),
        ]),
      ),
    ));
    expect(tester.getTopLeft(find.text('Brit Mila')).dy, lessThan(tester.getTopLeft(find.text('Verses of praise')).dy));
  });
}
