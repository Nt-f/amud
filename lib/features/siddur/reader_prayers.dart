import 'package:siddur_engine/siddur_engine.dart';

import 'reader_jump.dart';

/// The jump bar at [JumpDetail.parts]: each tefillah of the service by its
/// own name (Baruch She'amar, Ashrei, Yotzer Or, Shema, Shemoneh Esrei,
/// Tachanun), and neither the headings that only hold others (Preparatory
/// Prayers, Post Amidah) nor what's inside a tefillah (the blessings of the
/// Amidah, a Kaddish).
///
/// The names follow the lines' own place in the davening
/// ([SegmentItem.graphNode], from corpus/nodes.json), not the headings: the
/// siddurim cut those differently, and some print all of Pesukei DeZimra
/// under one.

const _amidah = ('Shemoneh Esrei', 'שמונה עשרה');
const _musaf = ('Musaf', 'מוסף');
const _korbanot = ('Korbanot', 'קרבנות');
const _shema = ('Shema', 'שמע');
const _tachanun = ('Tachanun', 'תחנון');
const _torah = ('Torah Reading', 'קריאת התורה');
const _returning = ('Returning the Torah', 'הכנסת ספר תורה');
const _hallel = ('Hallel', 'הלל');
const _vayevarech = ('Vayevarech David', 'ויברך דוד');

/// A line that belongs to the tefillah before it.
const _within = ('', '');

/// A line that is a place of its own only where it has its own section (a Mi
/// Sheberach among the communal prayers, not one printed in the reading).
const _named = ('*', '');

/// The tefillah of each node; one missing here goes by its section's title.
/// A node ending in a dot stands for all under it that aren't listed.
const tefillot = <String, (String, String)>{
  'kaddish.': _within,
  'personal_prayer': _within,
  'morning.modeh_ani': ('Modeh Ani', 'מודה אני'),
  'morning.netilat_yadayim': ('Netilat Yadayim', 'נטילת ידים'),
  'morning.asher_yatzar': ('Asher Yatzar', 'אשר יצר'),
  'morning.elokai_neshama': ('Elokai Neshama', 'אלקי נשמה'),
  'morning.birkot_hatorah': ('Torah Blessings', 'ברכות התורה'),
  'morning.birkot_hashachar': ('Morning Blessings', 'ברכות השחר'),
  'morning.yehi_ratzon': _within,
  'morning.tzitzit': ('Tzitzit', 'ציצית'),
  'morning.tallit': ('Tallit', 'טלית'),
  'morning.tefillin': ('Tefillin', 'תפילין'),
  'morning.ma_tovu': ('Ma Tovu', 'מה טובו'),
  'morning.adon_olam': ('Adon Olam', 'אדון עולם'),
  'morning.yigdal': ('Yigdal', 'יגדל'),
  'morning.akeidah': ('Akedah', 'עקידה'),
  'morning.patach_eliyahu': ('Petichat Eliyahu', 'פתיחת אליהו'),
  'morning.leolam_yehei_adam': ("Le'olam Yehei Adam", 'לעולם יהא אדם'),
  'korbanot.': _korbanot,
  'mincha.korbanot': _korbanot,
  'pz.hodu': ('Hodu', 'הודו'),
  'pz.mizmor_shir_chanukat': ('Mizmor Shir', 'מזמור שיר חנכת הבית'),
  'x.pz.haaderet': ('HaAderet VeHaEmunah', 'האדרת והאמונה'),
  'pz.baruch_sheamar': ("Barukh She'amar", 'ברוך שאמר'),
  'pz.mizmor_letoda': ('Mizmor Letoda', 'מזמור לתודה'),
  'pz.shabbat_psalms': ('Psalms for Shabbat', 'מזמורים לשבת'),
  'pz.yehi_chevod': ('Yehi Chevod', 'יהי כבוד'),
  'pz.ashrei': ('Ashrei', 'אשרי'),
  'pz.halleluyah': ('Psalms 146-150', 'הללויה'),
  'pz.baruch_hashem_leolam': ('Barukh Hashem LeOlam', "ברוך ה' לעולם"),
  'pz.vayevarech_david': _vayevarech,
  'pz.shirat_hayam': ('Az Yashir', 'אז ישיר'),
  'pz.nishmat': ('Nishmat', 'נשמת'),
  'pz.shochen_ad': ('Shochen Ad', 'שוכן עד'),
  'pz.yishtabach': ('Yishtabach', 'ישתבח'),
  'pz.shir_hamaalot_mimaamakim': ('Shir HaMaalot', 'שיר המעלות ממעמקים'),
  'barchu': ('Barchu', 'ברכו'),
  'shema.yotzer_or': ('Yotzer Or', 'יוצר אור'),
  'shema.hakol_yoducha': ('Yotzer Or', 'יוצר אור'),
  'shema.el_adon': ('El Adon', 'אל אדון'),
  'shema.lakel_asher_shavat': _within,
  'shema.kedusha_deyotzer': _within,
  'shema.ahava_rabba': ('Ahavah Rabbah', 'אהבה רבה'),
  'shema.ahavat_olam': ('Ahavat Olam', 'אהבת עולם'),
  'shema.shema': _shema,
  'shema.vehaya': _shema,
  'shema.vayomer': _shema,
  'shema.emet_veyatziv': ('Emet VeYatziv', 'אמת ויציב'),
  'shema.gaal_yisrael': _within,
  'shema.hamaariv_aravim': ("HaMa'ariv Aravim", 'המעריב ערבים'),
  'shema.emet_veemuna': ('Emet VeEmunah', 'אמת ואמונה'),
  'shema.hashkiveinu': ('Hashkiveinu', 'השכיבנו'),
  'shema.veshamru': ('Veshamru', 'ושמרו'),
  'shema.baruch_hashem_leolam_maariv': ('Barukh Hashem LeOlam', "ברוך ה' לעולם"),
  'shema.yiru_eineinu': _within,
  'amidah.': _amidah,
  'x.amidah': _amidah,
  'x.amidah.': _amidah,
  'tachanun.': _tachanun,
  'x.tachanun.': _tachanun,
  'avinu_malkeinu': ('Avinu Malkeinu', 'אבינו מלכנו'),
  'hallel': _hallel,
  'hallel.': _hallel,
  'torah.': _torah,
  'x.torah.ein_kamocha': _torah,
  'x.torah.achenu': _torah,
  'x.torah.veyazor_veyagen': _torah,
  'torah.mi_sheberach': _named,
  'torah.birkat_hagomel': _named,
  'torah.prayer_state': _named,
  'torah.prayer_soldiers': _named,
  'torah.yekum_purkan': ('Yekum Purkan', 'יקום פורקן'),
  'torah.haftarah_blessings': ('Haftarah', 'הפטרה'),
  'torah.birkat_hachodesh': ('Birkat HaChodesh', 'ברכת החודש'),
  'torah.yehalelu': _returning,
  'torah.uvnucho_yomar': _returning,
  'torah.ledavid_mizmor': _returning,
  'torah.mizmor_ledavid': _returning,
  'concl.ashrei': ('Ashrei', 'אשרי'),
  'x.torah.ashrei': ('Ashrei', 'אשרי'),
  'mincha.ashrei': ('Ashrei', 'אשרי'),
  'concl.lamnatzeach': ("Lamenatze'ach", 'למנצח'),
  'concl.uva_letzion': ('Uva Letzion', 'ובא לציון'),
  'concl.shir_shel_yom': ('Song of the Day', 'שיר של יום'),
  'concl.hoshienu': _within,
  'concl.barchi_nafshi': ('Barchi Nafshi', 'ברכי נפשי'),
  'concl.ledavid': ('LeDavid', "לדוד ה' אורי"),
  'concl.aleinu': ('Aleinu', 'עלינו'),
  'concl.kaveh': ('Kaveh', 'קוה'),
  'concl.ein_kelokeinu': ('Ein Keloheinu', 'אין כאלקינו'),
  'concl.pitum_haketoret': ('Pitum HaKetoret', 'פטום הקטורת'),
  'concl.tanna_devei_eliyahu': _within,
  'concl.adon_olam': ('Adon Olam', 'אדון עולם'),
  'concl.yigdal': ('Yigdal', 'יגדל'),
  'concl.anim_zemirot': ('Anim Zemirot', 'אנעים זמירות'),
  'concl.shesh_zechirot': ('Six Remembrances', 'שש זכירות'),
  'concl.ani_maamin': ('Thirteen Principles', 'אני מאמין'),
  'maariv.vehu_rachum': ('Vehu Rachum', 'והוא רחום'),
  'maariv.vayechulu': ('Vayechulu', 'ויכלו'),
  'maariv.magen_avot': ('Magen Avot', 'מגן אבות'),
  'sefirat_haomer': ('Sefirat HaOmer', 'ספירת העומר'),
  'x.omer.': _within,
  'kabbalat_shabbat.psalms': ('Lechu Neranena', 'לכו נרננה'),
  'kabbalat_shabbat.ana_bekoach': ('Ana Bekoach', 'אנא בכח'),
  'kabbalat_shabbat.lecha_dodi': ('Lekha Dodi', 'לכה דודי'),
  'kabbalat_shabbat.mizmor_shir': ('Mizmor Shir', 'מזמור שיר ליום השבת'),
  'kabbalat_shabbat.hashem_malach': _within,
  'kabbalat_shabbat.bameh_madlikin': ('Bameh Madlikin', 'במה מדליקין'),
};

final _takingOut = RegExp('torah', caseSensitive: false);
final _removing = RegExp('remov', caseSensitive: false);

(String, String)? _tefillahOf(SegmentItem it) {
  final node = it.graphNode;
  if (node == null) return null;
  bool under(RegExp re) => it.node.path.any(re.hasMatch);
  switch (node) {
    // Said in Tachanun, and again as the Torah is taken out.
    case 'tachanun.el_erech_apayim':
      return under(_takingOut) ? _torah : _within;
    // Beside the prayers for the congregation, not as the Torah is taken out.
    case 'torah.av_harachamim' when it.node.isLeaf && _avHaRachamim.hasMatch(it.node.en) && !under(_removing):
      return ('Av HaRachamim', 'אב הרחמים');
    // The end of the bedtime Shema.
    case 'concl.adon_olam' when under(_bedtime):
      return _within;
  }
  final t = tefillot[node] ?? tefillot[node.substring(0, node.indexOf('.') + 1)] ?? tefillot[node.substring(0, node.lastIndexOf('.') + 1)];
  return t == _amidah && it.node.path.any((p) => keyPointFor(p)?.$1 == _musaf.$1) ? _musaf : t;
}

final _avHaRachamim = RegExp('av harachamim', caseSensitive: false);
final _own = RegExp(r'^x\.'); // a node of this siddur's own
final _bedtime = RegExp('hamita|bedtime', caseSensitive: false);

/// Where a new stretch of the davening begins, set off by a divider.
int _stretch(String? node) => switch (node?.replaceFirst(_own, '').split('.').first) {
      'pz' => 1,
      'barchu' || 'shema' => 2,
      'amidah' => 3,
      _ => 0,
    };

/// Each tefillah in the reader's rows ([rows] holds what each row shows).
/// Opened on a single one (the Amidah), the sections in it.
List<JumpPoint> tefillahPoints(List<List<RenderItem>> rows) {
  final points = <JumpPoint>[];
  final sections = <JumpPoint>[];
  HeadingItem? title; // the section, until it has a place in the bar
  int? titleRow, rubricRow;
  String? current; // the tefillah being read
  var stretch = 0;
  // Each is listed once, though its lines may come back (Hodu's, after
  // Mizmor Shir): Ashrei and Adon Olam, said twice, have a node for each
  // time. Barchu is said again at the end.
  final listed = <String>{};
  // Right after an addition's label, its first tefillah is the same place;
  // the sections in it aren't more places.
  var labelled = false, inAddition = false;
  void add(String en, String he, int row, {bool part = false}) {
    points.add(JumpPoint(en, he, row: row, part: part && points.isNotEmpty));
    current = en;
  }

  for (final (r, items) in rows.indexed) {
    for (final it in items) {
      switch (it) {
        case HeadingItem h:
          rubricRow = null;
          titleRow = r;
          if (h.level <= 2) title = h.level == 0 ? null : h;
          if (h.level == 1 && kaddishTitle.hasMatch(h.node.en) == false) sections.add(JumpPoint(h.node.en, h.node.he, row: r));
        case InsertedSectionItem ins:
          add(ins.labelEn, ins.labelHe, r);
          labelled = inAddition = true;
        case SegmentItem si when !si.excluded && si.kind != SegmentKind.note:
          if (si.kind != SegmentKind.prayer) {
            rubricRow ??= r;
            continue;
          }
          final row = titleRow ?? rubricRow ?? r;
          final heading = title;
          titleRow = rubricRow = title = null;
          var t = _tefillahOf(si);
          if (t == _within) continue;
          // A line of the Shema quoted in the morning's korbanot isn't it.
          if (t != null && stretch < 2 && points.isNotEmpty && _stretch(si.graphNode) == 2 && _morning.contains(current)) {
            if (!_opensShema.contains(si.graphNode)) continue;
          }
          final mapped = t != null && t != _named;
          if (!mapped) {
            if (t == _named && heading?.node.isLeaf != true) continue;
            if (heading == null || inAddition || kaddishTitle.hasMatch(heading.node.en)) continue;
            t = (heading.node.en, heading.node.he);
          }
          if (labelled) {
            labelled = false;
            current = t.$1;
            continue;
          }
          if (t.$1 == current) continue;
          final id = '${mapped ? si.graphNode!.replaceFirst(_own, '').split('.').first : ''} ${t.$1}';
          if (!listed.add(id) && !(si.graphNode == 'barchu' && stretch > 2)) continue;
          if (mapped) inAddition = false;
          // One place to a row (a linear page sets several lines as one).
          if (points.isNotEmpty && points.last.row == row) {
            current = t.$1;
            continue;
          }
          final s = _stretch(si.graphNode);
          add(t.$1, t.$2, row, part: s > stretch);
          if (s > stretch) stretch = s;
        default:
          break;
      }
    }
  }
  return points.length < 2 && sections.length > 1 ? sections : points;
}

final kaddishTitle = RegExp('kaddish', caseSensitive: false);
const _opensShema = {'barchu', 'shema.yotzer_or', 'shema.hamaariv_aravim'};
final _morning = {
  for (final MapEntry(:key, :value) in tefillot.entries)
    if (key.startsWith('morning.') || key.startsWith('korbanot.')) value.$1,
};
