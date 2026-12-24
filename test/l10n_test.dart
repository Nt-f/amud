import 'dart:io';
import 'package:flutter/widgets.dart';
import 'package:amud/core/l10n.dart';
import 'package:amud/core/settings.dart';
import 'package:amud/features/setup/whats_new.dart';
import 'package:amud/features/siddur/reader_settings_sheet.dart';
import 'package:amud/features/zmanim/zman_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  translationCoverage();
  test('Ashkenazi spelling', () {
    expect(ashkenaziSpelling('Sukkot IV (CH\'\'M)'), 'Sukkos IV (CH\'\'M)');
    expect(ashkenaziSpelling('Kabbalat Shabbat'), 'Kabbalas Shabbos');
    // No tav to soften: the same in either spelling.
    expect(ashkenaziSpelling('Shalom Rav at weekday Maariv'), 'Shalom Rav at weekday Maariv');
    expect(ashkenaziSpelling('Selichot custom'), 'Selichos custom');
    expect(ashkenaziSpelling('Minhag Polin'), 'Minhag Polin');
    expect(ashkenaziSpelling('Minhag Lita'), 'Minhag Lita');
    expect(ashkenaziSpelling('Weekday Shacharit'), 'Weekday Shacharis');
    expect(ashkenaziSpelling('Al Naharot · Shir HaMaalot'), 'Al Naharos · Shir HaMaalos');
    expect(ashkenaziSpelling('Techelet'), 'Techeles');
    expect(ashkenaziSpelling('Ahavat Olam'), 'Ahavas Olam');
    expect(ashkenaziSpelling('Petichat Eliyahu'), 'Petichas Eliyahu');
    expect(ashkenaziSpelling('HaAderet VeHaEmunah'), 'HaAderes VeHaEmunah');
    expect(ashkenaziSpelling('Emet VeYatziv'), 'Emes VeYatziv');
    expect(ashkenaziSpelling('For the conductor, on the Gittit'), 'For the conductor, on the Gittis');
    expect(ashkenaziSpelling("On Yom HaAtzma'ut"), 'On Yom HaAtzmaus');
    expect(ashkenaziSpelling('Parashat Ki Tisa, Ki Tetzeh and Ki Tavo'), 'Parshas Ki Sisa, Ki Seitzei and Ki Savo');
    expect(ashkenaziSpelling("Vayera, Vayetze, Miketz, Va'era"), "Vayeira, Vayeitzei, Mikeitz, Va'eira");
    expect(ashkenaziSpelling("V'Zot HaBerachah; tzara'at"), "V'Zos HaBerachah; tzara'as");
    expect(ashkenaziSpelling("Terumot and ma'asrot, terumat ma'aser; prugiyot"), "Terumos and ma'asros, terumas ma'aser; prugiyos");
    expect(ashkenaziSpelling('the letters Yod and Vav'), 'the letters Yud and Vov');
    expect(ashkenaziSpelling("Va'etchanan, Toledot, Ki Tissa; the Haftarah"), "Va'eschanan, Toldos, Ki Sissa; the Haftorah");
    expect(ashkenaziSpelling("Say Ya'aleh VeYavo"), "Say Ya'aleh V'Yovo");
    expect(ashkenaziSpelling('the Festival of Matzot; Mashiach'), 'the Festival of Matzos; Moshiach');
    expect(ashkenaziSpelling('Birkat Hamazon'), 'Birchas Hamazon');
    expect(ashkenaziSpelling('Shabbat Shuva, Shemini Atzeret'), 'Shabbos Shuva, Shemini Atzeres');
    expect(ashkenaziSpelling('SHAVUOT'), 'SHAVUOS');
    expect(ashkenaziSpelling('Ketubot, Bava Batra and Tosafot'), 'Kesubos, Bava Basra and Tosafos');
    expect(ashkenaziSpelling('Page (tzurat hadaf)'), 'Page (tzuras hadaf)');
    expect(ashkenaziSpelling('Tiferet, Malkhut'), 'Tiferes, Malchus');
    expect(ashkenaziSpelling('Day 13h 2m · shaah zmanit 65.2 min'), 'Day 13h 2m · shaah zmanis 65.2 min');
    expect(ashkenaziSpelling('4.50 shaot zmaniyot (GRA)'), '4.50 shaos zmaniyos (GRA)');
    expect(ashkenaziSpelling('The aliyot you finished'), 'The aliyos you finished');
    expect(ashkenaziSpelling('Each prayer in the service: Tallit, Tefillin, Modeh Ani'), 'Each prayer in the service: Tallis, Tefillin, Modeh Ani');
    // Doesn't touch words that merely contain a term.
    expect(ashkenaziSpelling('Alphabet and betting'), 'Alphabet and betting');
  });

  test('translations fall back to English', () {
    const he = AppText(lang: UiLanguage.he, ashkenazi: false, child: SizedBox());
    const yi = AppText(lang: UiLanguage.yi, ashkenazi: true, child: SizedBox());
    expect(he.tr('Settings'), 'הגדרות');
    expect(yi.tr('Settings'), 'איינשטעלונגען');
    expect(yi.tr('{n} minutes', {'n': 18}), '18 מינוט');
    expect(yi.tr('Untranslated Shabbat string'), 'Untranslated Shabbos string');
    expect(yi.hebcalLocale, 'he-x-NoNikud');
    expect(const AppText(lang: UiLanguage.en, ashkenazi: true, child: SizedBox()).hebcalLocale, 'ashkenazi');
  });

  // tr() is given these as data, so the literal check below can't see them.
  test('jump bar hints and new features are translated', () {
    const he = AppText(lang: UiLanguage.he, ashkenazi: false, child: SizedBox());
    const yi = AppText(lang: UiLanguage.yi, ashkenazi: true, child: SizedBox());
    final texts = [
      for (final d in JumpDetail.values) jumpDetailHint(d),
      for (final f in features) ...[f.title, f.body],
      // Home's and the Siddur tab's labels passed on by name.
      'Why today?', 'Prepare for tomorrow', 'Morning', 'Blessings', 'Closing & night', 'Siddurim', 'Default', 'Make default', 'Netz', 'Tzeit', 'Notifications & learning',
    ];
    for (final t in texts) {
      expect(he.tr(t), isNot(t), reason: t);
      expect(yi.tr(t), isNot(yi.term(t)), reason: t);
    }
  });

  test('zman opinions and custom zman descriptions are translated', () {
    const he = AppText(lang: UiLanguage.he, ashkenazi: false, child: SizedBox());
    const yi = AppText(lang: UiLanguage.yi, ashkenazi: true, child: SizedBox());
    for (final d in builtInZmanim) {
      final o = d.opinion;
      // A bare angle ("16.1°") reads the same in every language.
      if (o == null || RegExp(r'^[\d.]+°$').hasMatch(o)) continue;
      expect(he.tr(o), isNot(o), reason: d.key);
      expect(yi.tr(o), isNot(o), reason: d.key);
    }
    const offset = CustomZman(id: 'a', name: 'a', kind: CustomZmanKind.offset, minutes: -13.5);
    const angle = CustomZman(id: 'b', name: 'b', kind: CustomZmanKind.degrees, value: 7.5, rising: true);
    const hours = CustomZman(id: 'c', name: 'c', kind: CustomZmanKind.shaahZmanit, value: 4.5, system: 'mga');
    expect(offset.describe(he), '13.5 דק׳ לפני שקיעת החמה');
    expect(angle.describe(he), 'השמש 7.50° מתחת לאופק (בוקר)');
    expect(hours.describe(yi), '4.50 שעות זמניות (מג״א)');
    const ashkenazi = AppText(lang: UiLanguage.en, ashkenazi: true, child: SizedBox());
    expect(offset.describe(ashkenazi), '13.5 min before Sunset (Shkiah)');
    expect(hours.describe(ashkenazi), '4.50 shaos zmaniyos (MGA)');
  });
}

/// Every interface string in the code has a Hebrew and a Yiddish
/// translation: a missing one silently falls back to English.
void translationCoverage() {
  test('every literal passed to tr() is translated into Hebrew and Yiddish', () {
    final literal = RegExp(r"""\.tr\(\s*(?:'((?:[^'\\]|\\.)*)'|"((?:[^"\\]|\\.)*)")\s*[,)]""");
    final he = const AppText(lang: UiLanguage.he, ashkenazi: false, child: SizedBox());
    final yi = const AppText(lang: UiLanguage.yi, ashkenazi: false, child: SizedBox());
    // Symbols and technical terms that read the same in every language.
    const same = {'×{n}', 'API'};
    final missing = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      if (f.path.endsWith('l10n.dart')) continue;
      for (final m in literal.allMatches(f.readAsStringSync())) {
        final key = (m.group(1) ?? m.group(2)!).replaceAll("\\'", "'").replaceAll('\\"', '"');
        if (same.contains(key)) continue;
        if (he.tr(key) == key || yi.tr(key) == key) missing.add('${f.path}: $key');
      }
    }
    expect(missing, isEmpty, reason: 'add these to _strings in lib/core/l10n.dart');
  });
}
