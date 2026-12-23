import 'package:hebcal/hebcal.dart' show PlainDate;
import 'package:url_launcher/url_launcher.dart';

import '../../core/analytics.dart';

/// Learning opens in OpenScroll: Amud says what's learned today and finds
/// the sefer, and OpenScroll is where it's read. Its links are listed in its
/// docs/deep-links.md; each opens the app where it's installed and the web
/// reader where it isn't.
Uri openScrollLink(String page) => Uri.parse('https://openscroll.ink/app/#/$page');

/// Opens [page] of OpenScroll.
Future<void> openOpenScroll(String page) async {
  analytics.event('openscroll_open', {'page': page.split(RegExp('[/?]')).first});
  await launchUrl(openScrollLink(page), mode: LaunchMode.externalApplication);
}

/// Hebcal's schedules that OpenScroll has the sefarim for. It names them the
/// same, in small letters.
const _programmes = {
  'dafYomi', 'dirshuAmudYomi', 'dafWeekly', 'yerushalmi-schottenstein', 'mishnaYomi', 'perekYomi', 'kitzurShulchanAruch', //
  'chofetzChaim', 'shemiratHaLashon', 'rambam1', 'rambam3', 'seferHaMitzvot',
};

/// The page with [schedule]'s learning for [date], or null for a schedule
/// OpenScroll doesn't have.
String? learningPage(String schedule, PlainDate date) => !_programmes.contains(schedule)
    ? null
    : 'learn?cal=${schedule.toLowerCase()}&day=${date.year}-${'${date.month}'.padLeft(2, '0')}-${'${date.day}'.padLeft(2, '0')}';

/// A tractate of the Bavli or a masechta of the Mishnah, for finding it by
/// name.
class LearningBook {
  /// Its name on Sefaria, which the search synonyms go by.
  final String id;
  final String en;
  final String he;
  final String seder;
  final String sederHe;
  final bool gemara;

  /// Its name in OpenScroll's links.
  final String openScroll;

  /// The last daf, for a tractate.
  final int lastDaf;
  const LearningBook.gemara(this.id, this.he, this.seder, this.sederHe, this.openScroll, this.lastDaf)
      : en = id,
        gemara = true;
  const LearningBook.mishnah(this.id, this.en, this.he, this.seder, this.sederHe, this.openScroll)
      : gemara = false,
        lastDaf = 0;

  /// The book's page. Two volumes hold several small tractates.
  String get page => gemara
      ? 'library/talmud-bavli/${switch (openScroll) {
          'horayos' => 'horayos-eduyos',
          'meilah' || 'tamid' => 'meilah-kinnim-tamid-middos',
          final t => t.replaceAll('_', '-'),
        }}'
      : 'library/mishnios/$openScroll';

  /// The page of an amud ("31b") of a tractate.
  String daf(String amud) => 'daf/$openScroll/$amud';
}

/// The Bavli and then the Mishnah, each in its own order.
const learningBooks = [
  LearningBook.gemara('Berakhot', 'ברכות', 'Zeraim', 'זרעים', 'berachos', 64),
  LearningBook.gemara('Shabbat', 'שבת', 'Moed', 'מועד', 'shabbos', 157),
  LearningBook.gemara('Eruvin', 'עירובין', 'Moed', 'מועד', 'eruvin', 105),
  LearningBook.gemara('Pesachim', 'פסחים', 'Moed', 'מועד', 'pesachim', 121),
  LearningBook.gemara('Rosh Hashanah', 'ראש השנה', 'Moed', 'מועד', 'rosh_hashanah', 35),
  LearningBook.gemara('Yoma', 'יומא', 'Moed', 'מועד', 'yoma', 88),
  LearningBook.gemara('Sukkah', 'סוכה', 'Moed', 'מועד', 'succah', 56),
  LearningBook.gemara('Beitzah', 'ביצה', 'Moed', 'מועד', 'beitzah', 40),
  LearningBook.gemara('Taanit', 'תענית', 'Moed', 'מועד', 'taanis', 31),
  LearningBook.gemara('Megillah', 'מגילה', 'Moed', 'מועד', 'megillah', 32),
  LearningBook.gemara('Moed Katan', 'מועד קטן', 'Moed', 'מועד', 'moed_katan', 29),
  LearningBook.gemara('Chagigah', 'חגיגה', 'Moed', 'מועד', 'chagigah', 27),
  LearningBook.gemara('Yevamot', 'יבמות', 'Nashim', 'נשים', 'yevamos', 122),
  LearningBook.gemara('Ketubot', 'כתובות', 'Nashim', 'נשים', 'kesubos', 112),
  LearningBook.gemara('Nedarim', 'נדרים', 'Nashim', 'נשים', 'nedarim', 91),
  LearningBook.gemara('Nazir', 'נזיר', 'Nashim', 'נשים', 'nazir', 66),
  LearningBook.gemara('Sotah', 'סוטה', 'Nashim', 'נשים', 'sotah', 49),
  LearningBook.gemara('Gittin', 'גיטין', 'Nashim', 'נשים', 'gittin', 90),
  LearningBook.gemara('Kiddushin', 'קידושין', 'Nashim', 'נשים', 'kiddushin', 82),
  LearningBook.gemara('Bava Kamma', 'בבא קמא', 'Nezikin', 'נזיקין', 'bava_kamma', 119),
  LearningBook.gemara('Bava Metzia', 'בבא מציעא', 'Nezikin', 'נזיקין', 'bava_metzia', 119),
  LearningBook.gemara('Bava Batra', 'בבא בתרא', 'Nezikin', 'נזיקין', 'bava_basra', 176),
  LearningBook.gemara('Sanhedrin', 'סנהדרין', 'Nezikin', 'נזיקין', 'sanhedrin', 113),
  LearningBook.gemara('Makkot', 'מכות', 'Nezikin', 'נזיקין', 'makkos', 24),
  LearningBook.gemara('Shevuot', 'שבועות', 'Nezikin', 'נזיקין', 'shevuos', 49),
  LearningBook.gemara('Avodah Zarah', 'עבודה זרה', 'Nezikin', 'נזיקין', 'avodah_zarah', 76),
  LearningBook.gemara('Horayot', 'הוריות', 'Nezikin', 'נזיקין', 'horayos', 14),
  LearningBook.gemara('Zevachim', 'זבחים', 'Kodashim', 'קדשים', 'zevachim', 120),
  LearningBook.gemara('Menachot', 'מנחות', 'Kodashim', 'קדשים', 'menachos', 110),
  LearningBook.gemara('Chullin', 'חולין', 'Kodashim', 'קדשים', 'chullin', 142),
  LearningBook.gemara('Bekhorot', 'בכורות', 'Kodashim', 'קדשים', 'bechoros', 61),
  LearningBook.gemara('Arakhin', 'ערכין', 'Kodashim', 'קדשים', 'arachin', 34),
  LearningBook.gemara('Temurah', 'תמורה', 'Kodashim', 'קדשים', 'temurah', 34),
  LearningBook.gemara('Keritot', 'כריתות', 'Kodashim', 'קדשים', 'kereisos', 28),
  LearningBook.gemara('Meilah', 'מעילה', 'Kodashim', 'קדשים', 'meilah', 22),
  LearningBook.gemara('Tamid', 'תמיד', 'Kodashim', 'קדשים', 'tamid', 33),
  LearningBook.gemara('Niddah', 'נדה', 'Tahorot', 'טהרות', 'niddah', 73),
  LearningBook.mishnah('Mishnah Berakhot', 'Berakhot', 'ברכות', 'Zeraim', 'זרעים', 'berachos'),
  LearningBook.mishnah('Mishnah Peah', 'Peah', 'פאה', 'Zeraim', 'זרעים', 'peah'),
  LearningBook.mishnah('Mishnah Demai', 'Demai', 'דמאי', 'Zeraim', 'זרעים', 'demai'),
  LearningBook.mishnah('Mishnah Kilayim', 'Kilayim', 'כלאים', 'Zeraim', 'זרעים', 'kilayim'),
  LearningBook.mishnah('Mishnah Sheviit', 'Sheviit', 'שביעית', 'Zeraim', 'זרעים', 'sheviis'),
  LearningBook.mishnah('Mishnah Terumot', 'Terumot', 'תרומות', 'Zeraim', 'זרעים', 'terumos'),
  LearningBook.mishnah('Mishnah Maasrot', 'Maasrot', 'מעשרות', 'Zeraim', 'זרעים', 'maasros'),
  LearningBook.mishnah('Mishnah Maaser Sheni', 'Maaser Sheni', 'מעשר שני', 'Zeraim', 'זרעים', 'maaser-sheni'),
  LearningBook.mishnah('Mishnah Challah', 'Challah', 'חלה', 'Zeraim', 'זרעים', 'challah'),
  LearningBook.mishnah('Mishnah Orlah', 'Orlah', 'ערלה', 'Zeraim', 'זרעים', 'orlah'),
  LearningBook.mishnah('Mishnah Bikkurim', 'Bikkurim', 'ביכורים', 'Zeraim', 'זרעים', 'bikkurim'),
  LearningBook.mishnah('Mishnah Shabbat', 'Shabbat', 'שבת', 'Moed', 'מועד', 'shabbos'),
  LearningBook.mishnah('Mishnah Eruvin', 'Eruvin', 'עירובין', 'Moed', 'מועד', 'eruvin'),
  LearningBook.mishnah('Mishnah Pesachim', 'Pesachim', 'פסחים', 'Moed', 'מועד', 'pesachim'),
  LearningBook.mishnah('Mishnah Shekalim', 'Shekalim', 'שקלים', 'Moed', 'מועד', 'shekalim'),
  LearningBook.mishnah('Mishnah Yoma', 'Yoma', 'יומא', 'Moed', 'מועד', 'yoma'),
  LearningBook.mishnah('Mishnah Sukkah', 'Sukkah', 'סוכה', 'Moed', 'מועד', 'succah'),
  LearningBook.mishnah('Mishnah Beitzah', 'Beitzah', 'ביצה', 'Moed', 'מועד', 'beitzah'),
  LearningBook.mishnah('Mishnah Rosh Hashanah', 'Rosh Hashanah', 'ראש השנה', 'Moed', 'מועד', 'rosh-hashana'),
  LearningBook.mishnah("Mishnah Ta'anit", "Ta'anit", 'תענית', 'Moed', 'מועד', 'taanis'),
  LearningBook.mishnah('Mishnah Megillah', 'Megillah', 'מגילה', 'Moed', 'מועד', 'megillah'),
  LearningBook.mishnah('Mishnah Moed Katan', 'Moed Katan', 'מועד קטן', 'Moed', 'מועד', 'moed-katan'),
  LearningBook.mishnah('Mishnah Chagigah', 'Chagigah', 'חגיגה', 'Moed', 'מועד', 'chagigah'),
  LearningBook.mishnah('Mishnah Yevamot', 'Yevamot', 'יבמות', 'Nashim', 'נשים', 'yevamos'),
  LearningBook.mishnah('Mishnah Ketubot', 'Ketubot', 'כתובות', 'Nashim', 'נשים', 'kesubos'),
  LearningBook.mishnah('Mishnah Nedarim', 'Nedarim', 'נדרים', 'Nashim', 'נשים', 'nedarim'),
  LearningBook.mishnah('Mishnah Nazir', 'Nazir', 'נזיר', 'Nashim', 'נשים', 'nazir'),
  LearningBook.mishnah('Mishnah Sotah', 'Sotah', 'סוטה', 'Nashim', 'נשים', 'sotah'),
  LearningBook.mishnah('Mishnah Gittin', 'Gittin', 'גיטין', 'Nashim', 'נשים', 'gittin'),
  LearningBook.mishnah('Mishnah Kiddushin', 'Kiddushin', 'קידושין', 'Nashim', 'נשים', 'kiddushin'),
  LearningBook.mishnah('Mishnah Bava Kamma', 'Bava Kamma', 'בבא קמא', 'Nezikin', 'נזיקין', 'bava-kamma'),
  LearningBook.mishnah('Mishnah Bava Metzia', 'Bava Metzia', 'בבא מציעא', 'Nezikin', 'נזיקין', 'bava-metzia'),
  LearningBook.mishnah('Mishnah Bava Batra', 'Bava Batra', 'בבא בתרא', 'Nezikin', 'נזיקין', 'bava-basra'),
  LearningBook.mishnah('Mishnah Sanhedrin', 'Sanhedrin', 'סנהדרין', 'Nezikin', 'נזיקין', 'sanhedrin'),
  LearningBook.mishnah('Mishnah Makkot', 'Makkot', 'מכות', 'Nezikin', 'נזיקין', 'makkos'),
  LearningBook.mishnah('Mishnah Shevuot', 'Shevuot', 'שבועות', 'Nezikin', 'נזיקין', 'shevuos'),
  LearningBook.mishnah('Mishnah Eduyot', 'Eduyot', 'עדיות', 'Nezikin', 'נזיקין', 'eduyos'),
  LearningBook.mishnah('Mishnah Avodah Zarah', 'Avodah Zarah', 'עבודה זרה', 'Nezikin', 'נזיקין', 'avodah-zarah'),
  LearningBook.mishnah('Pirkei Avot', 'Avot', 'אבות', 'Nezikin', 'נזיקין', 'avos'),
  LearningBook.mishnah('Mishnah Horayot', 'Horayot', 'הוריות', 'Nezikin', 'נזיקין', 'horayos'),
  LearningBook.mishnah('Mishnah Zevachim', 'Zevachim', 'זבחים', 'Kodashim', 'קדשים', 'zevachim'),
  LearningBook.mishnah('Mishnah Menachot', 'Menachot', 'מנחות', 'Kodashim', 'קדשים', 'menachos'),
  LearningBook.mishnah('Mishnah Chullin', 'Chullin', 'חולין', 'Kodashim', 'קדשים', 'chullin'),
  LearningBook.mishnah('Mishnah Bekhorot', 'Bekhorot', 'בכורות', 'Kodashim', 'קדשים', 'bechoros'),
  LearningBook.mishnah('Mishnah Arakhin', 'Arakhin', 'ערכין', 'Kodashim', 'קדשים', 'arachin'),
  LearningBook.mishnah('Mishnah Temurah', 'Temurah', 'תמורה', 'Kodashim', 'קדשים', 'temurah'),
  LearningBook.mishnah('Mishnah Keritot', 'Keritot', 'כריתות', 'Kodashim', 'קדשים', 'kereisos'),
  LearningBook.mishnah('Mishnah Meilah', 'Meilah', 'מעילה', 'Kodashim', 'קדשים', 'meilah'),
  LearningBook.mishnah('Mishnah Tamid', 'Tamid', 'תמיד', 'Kodashim', 'קדשים', 'tamid'),
  LearningBook.mishnah('Mishnah Middot', 'Middot', 'מדות', 'Kodashim', 'קדשים', 'middos'),
  LearningBook.mishnah('Mishnah Kinnim', 'Kinnim', 'קינים', 'Kodashim', 'קדשים', 'kinnim'),
  LearningBook.mishnah('Mishnah Kelim', 'Kelim', 'כלים', 'Tahorot', 'טהרות', 'keilim'),
  LearningBook.mishnah('Mishnah Oholot', 'Oholot', 'אהלות', 'Tahorot', 'טהרות', 'oholos'),
  LearningBook.mishnah('Mishnah Negaim', 'Negaim', 'נגעים', 'Tahorot', 'טהרות', 'negaim'),
  LearningBook.mishnah('Mishnah Parah', 'Parah', 'פרה', 'Tahorot', 'טהרות', 'parah'),
  LearningBook.mishnah('Mishnah Tahorot', 'Tahorot', 'טהרות', 'Tahorot', 'טהרות', 'tohoros'),
  LearningBook.mishnah('Mishnah Mikvaot', 'Mikvaot', 'מקואות', 'Tahorot', 'טהרות', 'mikvaos'),
  LearningBook.mishnah('Mishnah Niddah', 'Niddah', 'נדה', 'Tahorot', 'טהרות', 'niddah'),
  LearningBook.mishnah('Mishnah Makhshirin', 'Makhshirin', 'מכשירין', 'Tahorot', 'טהרות', 'machshirin'),
  LearningBook.mishnah('Mishnah Zavim', 'Zavim', 'זבים', 'Tahorot', 'טהרות', 'zavim'),
  LearningBook.mishnah('Mishnah Tevul Yom', 'Tevul Yom', 'טבול יום', 'Tahorot', 'טהרות', 'tvul-yom'),
  LearningBook.mishnah('Mishnah Yadayim', 'Yadayim', 'ידים', 'Tahorot', 'טהרות', 'yadayim'),
  LearningBook.mishnah('Mishnah Oktzin', 'Oktzin', 'עוקצים', 'Tahorot', 'טהרות', 'uktzin'),
];
