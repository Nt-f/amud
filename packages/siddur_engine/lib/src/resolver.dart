import 'dart:convert';

import 'package:hebcal/hebcal.dart';

import 'analyzer.dart';
import 'condition.dart';
import 'corpus.dart';
import 'day_context.dart';
import 'model.dart';
import 'rubrics.dart';
import 'rules.dart';

/// Reads bundled files (gzip-compressed JSON etc.). The Flutter app
/// implements this with `rootBundle`; tests use `dart:io`.
abstract class TextSource {
  Future<List<int>> readBytes(String file);
}

/// Decodes gzip bytes. Injected so the engine stays free of dart:io.
typedef Gunzip = List<int> Function(List<int> bytes);

/// Loads books, versions and per-book rule overrides, with caching.
class SiddurLibrary {
  final TextSource source;
  final Gunzip gunzip;
  final String baseDir;
  Manifest? _manifest;
  final _indexes = <String, SchemaNode>{};
  final _texts = <String, Future<TextVersion>>{};

  SiddurLibrary(this.source, this.gunzip, {this.baseDir = 'assets/sefaria'});

  Future<Manifest> manifest() async =>
      _manifest ??= Manifest.fromJson(jsonDecode(utf8.decode(await source.readBytes('$baseDir/manifest.json')))
          as Map<String, dynamic>);

  Future<SchemaNode> index(BookInfo book) async {
    final cached = _indexes[book.slug];
    if (cached != null) return cached;
    final j = jsonDecode(utf8.decode(gunzip(await source.readBytes('$baseDir/${book.indexFile}'))))
        as Map<String, dynamic>;
    return _indexes[book.slug] = SchemaNode.parse(j['schema'] as Map<String, dynamic>);
  }

  Future<TextVersion> version(VersionInfo v) => _texts.putIfAbsent(v.file, () async {
        final j = jsonDecode(utf8.decode(gunzip(await source.readBytes('$baseDir/${v.file}'))))
            as Map<String, dynamic>;
        final text = j['text'];
        _patch(v.versionTitle.trim(), text);
        return TextVersion(v, text);
      });

  /// Fills known gaps in Sefaria versions: the cantillated Shema leaves
  /// its first two lines empty, which would otherwise drop "Shema Yisrael"
  /// whenever that version is preferred.
  static const _patches = {
    'Shema with Cantillation': {
      'Weekday/Shacharit/Blessings of the Shema/Shema': {
        // Deuteronomy 6:4, Miqra according to the Masorah (CC-BY-SA).
        0: '<b>שְׁמַ֖<big>ע</big> יִשְׂרָאֵ֑ל יְהֹוָ֥ה אֱלֹהֵ֖ינוּ יְהֹוָ֥ה&thinsp;<small>׀</small>&thinsp;אֶחָֽ<big>ד</big>׃</b>',
        1: '<small>בָּרוּךְ שֵׁם כְּבוֹד מַלְכוּתוֹ לְעוֹלָם וָעֶד׃</small>',
      },
    },
  };

  static void _patch(String title, Object? text) {
    final byPath = _patches[title];
    if (byPath == null) return;
    for (final e in byPath.entries) {
      Object? node = text;
      for (final p in e.key.split('/')) {
        node = node is Map ? node[p] : null;
      }
      if (node is! List) continue;
      for (final s in e.value.entries) {
        if (s.key < node.length && node[s.key] is String && (node[s.key] as String).trim().isEmpty) node[s.key] = s.value;
      }
    }
  }

  /// Registers an additional (e.g. user-downloaded) version.
  void putVersion(TextVersion v) => _texts[v.info.file] = Future.value(v);
}

/// Ordered version preference per language; the first version that has
/// text for a node is used (Sefaria-style merging).
class VersionSelection {
  final List<TextVersion> hebrew;
  final List<TextVersion> translation;
  const VersionSelection(this.hebrew, this.translation);

  (VersionInfo?, List<(String, String)>?) pick(List<TextVersion> list, List<String> path) {
    for (final v in list) {
      final s = v.segmentsAt(path);
      if (s != null) return (v.info, s);
    }
    return (null, null);
  }
}

/// How excluded (not-said-today) content is presented. [hide] removes whole
/// sections, lines and inline additions (and headings left empty); only the
/// other options beside one that is said stay, crossed out.
enum ExcludedDisplay { hide, collapse, dim }

class ResolveOptions {
  final ExcludedDisplay excluded;
  final bool showNotes;

  /// Replace the siddur's own halachic notes (and "if you forgot…" notes)
  /// with the app's short [CuratedNote]s, shown only on the days they apply.
  final bool conciseNotes;
  final bool showInstructions;
  final bool showTranslation;

  /// Hebrew text of the prayers themselves.
  final bool showHebrew;

  /// Languages for instructions, notes and speaker labels, independent of
  /// the prayer text languages.
  final bool notesHebrew;
  final bool notesTranslation;

  /// Node ids the user explicitly expanded despite being excluded.
  final Set<String> forceExpanded;

  /// Read after sunset, before the next dawn: the night's context. Birkat
  /// HaMazon follows it (Retzei at the Friday night meal), and what only
  /// the day that just ended adds (its Ya'aleh VeYavo) stays, folded, for
  /// a meal mostly eaten before sunset (see [SegmentItem.beforeSunset]).
  final ContextProvider? night;
  const ResolveOptions({
    this.excluded = ExcludedDisplay.collapse,
    this.showNotes = false,
    this.conciseNotes = false,
    this.showInstructions = true,
    this.showTranslation = true,
    this.showHebrew = true,
    this.notesHebrew = true,
    this.notesTranslation = true,
    this.forceExpanded = const {},
    this.night,
  });
}

/// Whether an item is governed by a condition, and its outcome today.
enum Applicability {
  /// Not conditional — always said.
  always,

  /// Conditional and applies today (highlight it).
  today,

  /// Conditional and does not apply today.
  notToday,

  /// Conditional, but depends on something we can't determine.
  unknown,
}

sealed class RenderItem {
  final String key;
  const RenderItem(this.key);
}

class HeadingItem extends RenderItem {
  final SchemaNode node;
  final int level;
  final Applicability applicability;
  final String? labelEn;
  final String? labelHe;
  const HeadingItem(super.key, this.node, this.level, this.applicability, this.labelEn, this.labelHe);
}

/// Marks the start of a section spliced in by an [InsertRule].
class InsertedSectionItem extends RenderItem {
  final SchemaNode node;
  final String labelEn;
  final String labelHe;
  const InsertedSectionItem(super.key, this.node, this.labelEn, this.labelHe);
}

/// A section that isn't said today, shown as a single collapsed row.
class CollapsedSectionItem extends RenderItem {
  final SchemaNode node;
  final String labelEn;
  final String labelHe;
  const CollapsedSectionItem(super.key, this.node, this.labelEn, this.labelHe);
}

/// A run of text inside a segment with its own applicability.
class ResolvedRun {
  final String html;
  final bool marker;
  final Applicability applicability;
  final String? labelEn;
  final String? labelHe;

  /// One of several alternatives side by side in the line.
  final bool option;

  /// Who says this run when it differs from the line's [SegmentItem.role].
  final String? role;

  /// What one does at these words (see [TextRun.gestures]).
  final List<String> gestures;
  const ResolvedRun(this.html, this.marker, this.applicability, this.labelEn, this.labelHe,
      {this.option = false, this.role, this.gestures = const []});
}

class ResolvedSegment {
  final Segment segment;
  final List<ResolvedRun> runs;
  const ResolvedSegment(this.segment, this.runs);
}

/// One row: Hebrew with (optionally) aligned translation.
class SegmentItem extends RenderItem {
  final SchemaNode node;
  final ResolvedSegment? he;
  final ResolvedSegment? tr;
  final SegmentKind kind;
  final Applicability applicability;
  final String? labelEn;
  final String? labelHe;

  /// Rendered dimmed/collapsed because it's not said today.
  final bool excluded;

  /// An instruction that only introduces the next line's condition ("On
  /// Rosh Chodesh say:"), which the reader can show as a label instead.
  final bool announces;

  /// One of several alternative lines (see [Segment.option]); shown crossed
  /// out rather than folded away when not said.
  final bool option;

  /// Said only in the chazzan's repetition (see [Segment.chazarah]).
  final bool chazarah;

  /// How it is read (corpus only; see [Segment.role]).
  final String? role;
  final String? voice;

  /// See [Segment.align].
  final String? align;

  /// See [Segment.fold].
  final String? fold;
  final String? foldHe;
  final String? select;

  /// The unit of the davening this line belongs to (`kaddish.half`), from
  /// the corpus: the line's own, else its section's.
  final String? graphNode;
  final List<String> gestures;
  final int? repeat;

  /// Not said tonight, but said on the day that ended at sunset: Birkat
  /// HaMazon's Ya'aleh VeYavo after a meal mostly eaten before sunset.
  final bool beforeSunset;
  const SegmentItem(super.key, this.node, this.he, this.tr, this.kind, this.applicability, this.labelEn,
      this.labelHe, this.excluded,
      {this.announces = false,
      this.option = false,
      this.chazarah = false,
      this.role,
      this.voice,
      this.align,
      this.fold,
      this.foldHe,
      this.select,
      this.graphNode,
      this.gestures = const [],
      this.repeat,
      this.beforeSunset = false});

  /// This line with only one language, to set the two apart (the linear
  /// reader's columns, or its Hebrew above a rule and English below).
  SegmentItem onlyHebrew() => _withSides(he, null);
  SegmentItem onlyTranslation() => _withSides(null, tr);

  SegmentItem _withSides(ResolvedSegment? h, ResolvedSegment? t) => SegmentItem(key, node, h, t, kind, applicability, labelEn, labelHe, excluded,
      announces: announces,
      option: option,
      chazarah: chazarah,
      role: role,
      voice: voice,
      align: align,
      fold: fold,
      foldHe: foldHe,
      select: select,
      graphNode: graphNode,
      gestures: gestures,
      repeat: repeat,
      beforeSunset: beforeSunset);
}

/// Consecutive segments that aren't said today, folded into one row.
class ExcludedGroupItem extends RenderItem {
  final List<SegmentItem> items;
  const ExcludedGroupItem(super.key, this.items);

  /// Distinct labels of the grouped conditions.
  List<String> get labelsEn => {for (final i in items) if (i.labelEn != null) i.labelEn!}.toList();
  List<String> get labelsHe => {for (final i in items) if (i.labelHe != null) i.labelHe!}.toList();

  /// Said only if the meal was mostly eaten before sunset.
  bool get beforeSunset => items.isNotEmpty && items.every((i) => i.beforeSunset);
}

/// Generated content (e.g. today's Omer count) inserted by the engine.
class DynamicItem extends RenderItem {
  final String kind;
  final Map<String, Object?> data;
  const DynamicItem(super.key, this.kind, this.data);
}

/// Provides a [DayContext] for a service; the app decides the date,
/// location (Israel/diaspora) and customs.
typedef ContextProvider = DayContext Function(Service service);

/// Produces the render list for a section of a book.
class SiddurResolver {
  final List<SectionRule> sectionRules;
  final List<SegmentRule> segmentRules;
  final List<InsertRule> insertRules;
  final List<CalloutRule> callouts;
  final List<ContentRule> contentRules;
  final List<CuratedNote> curatedNotes;
  final SegmentAnalyzer analyzer;

  /// Tagged segments for this book (see corpus.dart), used for every leaf
  /// whose selected Hebrew version is the corpus's.
  final Corpus? corpus;

  SiddurResolver({
    List<SectionRule>? sectionRules,
    this.segmentRules = const [],
    this.insertRules = const [],
    List<CalloutRule>? callouts,
    List<ContentRule>? contentRules,
    List<CuratedNote>? curatedNotes,
    this.analyzer = const SegmentAnalyzer(),
    this.corpus,
  })  : sectionRules = sectionRules ?? defaultSectionRules,
        callouts = callouts ?? defaultCallouts,
        contentRules = contentRules ?? defaultContentRules,
        curatedNotes = curatedNotes ?? const [];

  final _analysisCache = <String, List<Segment>>{};

  /// Curated notes already shown in the current [resolve] call.
  final _noted = <int>{};
  var _hideMode = false;

  /// Parses a per-book rules JSON (`{"sections": [...], "segments": [...]}`,
  /// and `notes` as in assets/rules/notes.json) and returns a resolver with
  /// those rules taking precedence.
  SiddurResolver withOverrides(Map<String, Object?> json) => SiddurResolver(
        sectionRules: [
          for (final r in (json['sections'] as List? ?? const [])) SectionRule.fromJson(r as Map<String, Object?>),
          ...sectionRules,
        ],
        segmentRules: [
          for (final r in (json['segments'] as List? ?? const [])) SegmentRule.fromJson(r as Map<String, Object?>),
          ...segmentRules,
        ],
        insertRules: [
          for (final r in (json['inserts'] as List? ?? const [])) InsertRule.fromJson(r as Map<String, Object?>),
          ...insertRules,
        ],
        callouts: callouts,
        contentRules: contentRules,
        curatedNotes: [
          ...curatedNotesFromJson({'notes': json['notes']}),
          ...curatedNotes,
        ],
        analyzer: analyzer,
        corpus: corpus,
      );

  /// Uses [corpus] for this book; its service-graph insertions replace the
  /// hand-written ones (rules.json) where it has any.
  SiddurResolver withCorpus(Corpus? corpus) => SiddurResolver(
        sectionRules: sectionRules,
        segmentRules: segmentRules,
        insertRules: corpus == null || corpus.inserts.isEmpty ? insertRules : corpus.inserts,
        callouts: callouts,
        contentRules: contentRules,
        curatedNotes: curatedNotes,
        analyzer: analyzer,
        corpus: corpus,
      );

  /// The corpus service of a leaf, where the corpus says which it belongs to.
  Service? _corpusService(SchemaNode node) => switch (corpus?.leaf(node.id)?.service) {
        'shacharit' => Service.shacharit,
        'mincha' => Service.mincha,
        'maariv' => Service.maariv,
        'musaf' => Service.musaf,
        _ => null,
      };

  static Service serviceFor(SchemaNode node, [Service fallback = Service.other]) {
    var s = fallback;
    for (final n in [...node.ancestors, node]) {
      for (final r in serviceRules) {
        if (r.title.hasMatch(n.en)) {
          s = r.service!;
          break;
        }
      }
    }
    return s;
  }

  SectionRule? sectionRuleFor(SchemaNode node) {
    final anc = node.ancestors.map((a) => a.en).toList();
    for (final r in sectionRules) {
      if (r.corpusDecides && corpus != null) continue;
      if (r.matches(node.en, anc)) return r;
    }
    return null;
  }

  /// The rule deciding whether [node] is said: its section rule, else (for
  /// a leaf in the corpus) the leaf's own condition.
  SectionRule? effectiveRuleFor(SchemaNode node) {
    final rule = sectionRuleFor(node);
    if (rule != null) return rule;
    final leafWhen = corpus?.leaf(node.id)?.when;
    if (leafWhen == null) return null;
    final ifs = [
      for (final m in RegExp(r'\bif_\w+').allMatches(leafWhen))
        if (corpus!.labels[m.group(0)] != null) corpus!.labels[m.group(0)]!
    ];
    final l = ifs.isNotEmpty
        ? RubricMatch(leafWhen, ['If: ${ifs.join(' / ')}'], ['If: ${ifs.join(' / ')}'])
        : labelsForCondition(leafWhen);
    return SectionRule(
        title: '^${RegExp.escape(node.en)}\$', when: leafWhen, labelEn: l?.labelEn ?? node.en, labelHe: l?.labelHe ?? node.he);
  }

  /// Whether [rule] holds for [ctx], as the reader judges it: customs the
  /// app doesn't offer (x_…) are off, and a condition true on any ordinary
  /// day ("not Tisha B'Av") counts as always said.
  Applicability ruleApplicability(SectionRule rule, DayContext ctx) {
    if (rule.when == 'true') return Applicability.always;
    final ap = _eval(rule.condition, ctx);
    return ap == Applicability.today && _ordinary(rule.when, ctx.service, ctx.il, ctx.minhagim) ? Applicability.always : ap;
  }

  static const _fastDayOnly = RubricMatch('fastDay', ['Fast day'], ['תענית']);
  static final _birkatKohanimLeaf = RegExp(r'[kc]oh?anim|priestly', caseSensitive: false);

  Applicability _eval(Condition c, DayContext ctx) {
    final unknown = <String>{};
    final v = c.eval(ctx.env, unknown);
    // Customs the corpus names but the app doesn't offer yet (x_…) are
    // off: the siddur's main text is said.
    unknown.removeWhere((id) => id.startsWith('x_'));
    if (unknown.isNotEmpty) return Applicability.unknown;
    return v ? Applicability.today : Applicability.notToday;
  }

  List<Segment> analyzed(VersionInfo v, SchemaNode leaf, List<(String, String)> raw) {
    final key = '${v.file}|${leaf.id}';
    return _analysisCache.putIfAbsent(key, () {
      final omer = RegExp(r'omer', caseSensitive: false).hasMatch(leaf.id);
      final segs = analyzer.analyze(raw, hebrew: v.language == 'he', omerSection: omer);
      if (v.language == 'he') {
        for (var i = 0; i < segs.length; i++) {
          final s = segs[i];
          if (s.kind != SegmentKind.prayer || s.rubric != null || s.hasInlineConditions) continue;
          final text = _normalized(s.html);
          for (final c in contentRules) {
            if ((c.within == null || c.within!.hasMatch(leaf.id)) && c.opening.hasMatch(text)) {
              s.rubric = RubricMatch(c.when, [c.labelEn], [c.labelHe]);
              // The note introducing it ("בחנוכה ופורים אומרים על הנסים…")
              // goes with it.
              final prev = i > 0 ? segs[i - 1] : null;
              if (prev != null && prev.kind != SegmentKind.prayer && prev.setsRubric != null && prev.rubric == null) {
                prev
                  ..rubric = s.rubric
                  ..announces = true;
              }
              break;
            }
          }
        }
      }
      for (final r in segmentRules) {
        if (r.path == leaf.id && r.index >= 0 && r.index < segs.length) {
          segs[r.index].rubric = RubricMatch(r.when, [r.labelEn], [r.labelHe]);
        }
      }
      return segs;
    });
  }

  /// Hebrew without markup, vowels or punctuation, for matching passages.
  static String _normalized(String html) => normalizeRubric(html)
      .replaceAll(RegExp(r'[^\u05d0-\u05ea ]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  /// Resolves [node] (a section or a leaf) into render items.
  List<RenderItem> resolve(SchemaNode node, VersionSelection versions, ContextProvider contexts,
      {ResolveOptions options = const ResolveOptions()}) {
    final out = <RenderItem>[];
    _noted.clear();
    _hideMode = options.excluded == ExcludedDisplay.hide;
    final baseLevel = node.path.length;
    final baseService = serviceFor(node, Service.shacharit);
    // Ancestor section rules apply to everything below.
    Applicability inherited = Applicability.always;
    for (final a in node.ancestors) {
      final r = sectionRuleFor(a);
      if (r != null) {
        final ap = _eval(r.condition, contexts(serviceFor(a, baseService)));
        if (ap == Applicability.notToday) inherited = ap;
      }
    }
    _resolveNode(node, versions, contexts, options, out, baseLevel, baseService, inherited, true);
    // A section opened on a day none of it is said (Hoshanot in Cheshvan)
    // would be a blank page when hiding: show what isn't said, folded.
    if (options.excluded == ExcludedDisplay.hide && !out.any((i) => i is SegmentItem || (i is DynamicItem && i.kind != 'leining'))) {
      return resolve(node, versions, contexts,
          options: ResolveOptions(
            excluded: ExcludedDisplay.collapse,
            showNotes: options.showNotes,
            conciseNotes: options.conciseNotes,
            showInstructions: options.showInstructions,
            showTranslation: options.showTranslation,
            showHebrew: options.showHebrew,
            notesHebrew: options.notesHebrew,
            notesTranslation: options.notesTranslation,
            forceExpanded: options.forceExpanded,
            night: options.night,
          ));
    }
    // One reading for the section, where several of its parts could show
    // it: at the blessings over the reading, where the siddur has them.
    final readings = [for (final i in out) if (i is DynamicItem && i.kind == 'leining') i];
    final keep = readings.where((i) => i.data['at'] == true).firstOrNull ?? readings.firstOrNull;
    out.removeWhere((i) => i is DynamicItem && i.kind == 'leining' && i != keep);
    _dropUnsaidOptionSets(out);
    return switch (options.excluded) {
      ExcludedDisplay.collapse => _group(out),
      ExcludedDisplay.hide => _pruneEmptyHeadings(_group(out, onlyBeforeSunset: true)),
      ExcludedDisplay.dim => _group(out, onlyBeforeSunset: true),
    };
  }

  /// Option lines are kept even when excluded so the unsaid ones can sit,
  /// crossed out, beside the one that is said; a set with none said (a
  /// plain weekday) is dropped in hide mode like any other line.
  void _dropUnsaidOptionSets(List<RenderItem> items) {
    var i = 0;
    while (i < items.length) {
      final it = items[i];
      if (it is! SegmentItem || !it.option) {
        i++;
        continue;
      }
      var j = i;
      while (j < items.length && items[j] is SegmentItem && (items[j] as SegmentItem).option) {
        j++;
      }
      final set = items.sublist(i, j).cast<SegmentItem>();
      if (set.every((s) => s.excluded) && _hideMode) {
        items.removeRange(i, j);
      } else {
        i = j;
      }
    }
  }

  /// Drops headings with nothing under them (their content was all hidden),
  /// keeping the top heading so the page is never blank.
  static List<RenderItem> _pruneEmptyHeadings(List<RenderItem> items) {
    final keep = List.filled(items.length, true);
    for (var i = 0; i < items.length; i++) {
      final h = items[i];
      if (h is! HeadingItem || h.level == 0) continue;
      var empty = true;
      for (var j = i + 1; j < items.length; j++) {
        final n = items[j];
        if (n is HeadingItem) {
          if (n.level <= h.level) break;
          continue;
        }
        empty = false;
        break;
      }
      keep[i] = !empty;
    }
    return [for (var i = 0; i < items.length; i++) if (keep[i]) items[i]];
  }

  /// Folds runs of 2+ excluded segments into [ExcludedGroupItem]s; lines
  /// said only if the meal was before sunset are always folded, apart.
  static List<RenderItem> _group(List<RenderItem> items, {bool onlyBeforeSunset = false}) {
    final out = <RenderItem>[];
    final buf = <SegmentItem>[];
    void flush() {
      if (buf.length >= 2 || (buf.isNotEmpty && buf.first.beforeSunset)) {
        out.add(ExcludedGroupItem('g:${buf.first.key}', List.of(buf)));
      } else {
        out.addAll(buf);
      }
      buf.clear();
    }

    for (final it in items) {
      if (it is SegmentItem && it.excluded && !it.option && (it.beforeSunset || !onlyBeforeSunset)) {
        if (buf.isNotEmpty && buf.first.beforeSunset != it.beforeSunset) flush();
        buf.add(it);
      } else {
        flush();
        out.add(it);
      }
    }
    flush();
    return out;
  }

  /// What is read from the Torah at this service, where it is the ordinary
  /// parsha: the whole of it on Shabbat morning, and the start of the
  /// coming Shabbat's, in three aliyot, on Shabbat afternoon, Monday and
  /// Thursday. Holidays,
  /// fasts and Rosh Chodesh have readings of their own, which the siddur
  /// prints.
  DynamicItem? _leining(DayContext ctx, String id) {
    final hd = ctx.hdate;
    final dow = hd.getDay();
    if (ctx.test('yomTov') || ctx.test('cholHamoed')) return null;
    final shabbatOf = dow == 6 && ctx.service != Service.mincha ? hd : hd.onOrAfter(6).addDays(dow == 6 ? 7 : 0);
    final weekday = (dow == 1 || dow == 4) && (ctx.service == Service.shacharit || ctx.service == Service.mincha) && !ctx.test('roshChodesh') && !ctx.test('fastDay') && !ctx.test('chanukah') && !ctx.test('purim');
    if (!(dow == 6 && (ctx.service == Service.shacharit || ctx.service == Service.mincha)) && !weekday) return null;
    final p = getSedra(shabbatOf.getFullYear(), ctx.il).lookup(shabbatOf);
    if (p.chag || p.parsha.isEmpty) return null;
    final r = ParshaReading.of(p.parsha);
    if (r == null) return null;
    final whole = dow == 6 && ctx.service == Service.shacharit;
    // Rosh Chodesh, Chanukah and the special Shabbatot read their own maftir.
    final special = whole &&
        (ctx.test('roshChodesh') || ctx.test('chanukah') || getHolidaysOnDate(hd, ctx.il).any((e) => e.hasFlag(Flags.specialShabbat)));
    final ranges = whole ? r.aliyot.take(special ? 6 : 7) : r.weekday;
    return DynamicItem('leining:$id', 'leining', {
      'parsha': r.parsha,
      'book': r.book,
      'scope': whole ? 'shabbat' : 'weekday',
      'special': special,
      'ranges': [for (final (b, e) in ranges) [b.chapter, b.verse, e.chapter, e.verse]],
    });
  }

  /// A siddur's whole Torah service printed as one section ("Reading of the
  /// Torah"), from taking out the Torah to returning it.
  static final _torahService = RegExp(r'torah reading|reading of the torah', caseSensitive: false);

  void _resolveNode(SchemaNode node, VersionSelection versions, ContextProvider contexts, ResolveOptions options,
      List<RenderItem> out, int baseLevel, Service service, Applicability inherited, bool isTop) {
    final svc = _corpusService(node) ?? serviceFor(node, service);
    // A leaf for several services (corpus `service: any`) leaves the service
    // open: its lines for one service are labelled, not hidden.
    final ctx = corpus?.leaf(node.id)?.service == 'any' ? contexts(svc).withoutService() : contexts(svc);
    // A corpus leaf's own condition counts unless the leaf was opened
    // directly (the reader asked for it by name).
    final own = sectionRuleFor(node);
    final rule = own ?? (isTop ? null : effectiveRuleFor(node));
    final ap = rule == null ? Applicability.always : ruleApplicability(rule, ctx);
    final excluded = inherited == Applicability.notToday || ap == Applicability.notToday;
    final forced = options.forceExpanded.contains(node.id);
    if (excluded && !forced && !isTop) {
      if (options.excluded != ExcludedDisplay.hide) {
        out.add(CollapsedSectionItem('c:${node.id}', node, rule?.labelEn ?? node.en, rule?.labelHe ?? node.he));
      }
      return;
    }
    out.add(HeadingItem('h:${node.id}', node, node.path.length - baseLevel, ap, rule?.labelEn, rule?.labelHe));

    final graph = corpus?.leaf(node.id)?.node;
    final readingHere = {'torah.reading', 'torah.aliyah_blessings'}.contains(graph);
    if (node.isLeaf &&
        !excluded &&
        (readingHere || rule?.when == 'torahReading' || (graph == 'torah.vayehi_binsoa' && _torahService.hasMatch(node.en)))) {
      final reading = _leining(ctx, node.id);
      if (reading != null) out.add(DynamicItem(reading.key, reading.kind, {...reading.data, 'at': readingHere}));
    }

    if (ap == Applicability.today && rule != null && RegExp('omer', caseSensitive: false).hasMatch(rule.when)) {
      final day = ctx.number('omerDay').toInt();
      if (day > 0) {
        final ev = OmerEvent(ctx.hdate, day);
        out.add(DynamicItem('omer:${node.id}', 'omer', {
          'day': day,
          'he': ev.getTodayIs('he'),
          'en': ev.getTodayIs('en'),
          'sefiraHe': ev.sefira(OmerLang.he),
          'sefiraEn': ev.sefira(OmerLang.en),
          'sefiraTranslit': ev.sefira(OmerLang.translit),
        }));
      }
    }

    if (!excluded) {
      final anc = node.ancestors.map((a) => a.en).toList();
      for (final c in callouts) {
        if (c.matches(node.en, anc) && _eval(Condition.parse(c.when), ctx) == Applicability.today) {
          out.add(DynamicItem('n:${node.id}:${c.en.hashCode}', 'note', {'en': c.en, 'he': c.he}));
        }
      }
    }

    if (node.isLeaf) {
      _resolveLeaf(node, versions, ctx, options, out, excluded && !forced);
      return;
    }
    final childInherited = excluded && !forced ? Applicability.notToday : Applicability.always;
    for (final c in node.children) {
      if (!excluded) _inserts(c, true, versions, contexts, options, out, baseLevel, svc);
      _resolveNode(c, versions, contexts, options, out, baseLevel, svc, childInherited, false);
      if (!excluded) _inserts(c, false, versions, contexts, options, out, baseLevel, svc);
    }
  }

  void _inserts(SchemaNode anchor, bool before, VersionSelection versions, ContextProvider contexts,
      ResolveOptions options, List<RenderItem> out, int baseLevel, Service svc) {
    for (final r in insertRules) {
      if (r.anchor != anchor.id || r.before != before) continue;
      var root = anchor;
      while (root.parent != null) {
        root = root.parent!;
      }
      final target = root.find(r.insert);
      if (target == null) continue;
      final ctx = contexts(serviceFor(anchor, svc));
      if (_eval(r.condition, ctx) != Applicability.today) continue;
      out.add(InsertedSectionItem('i:${r.anchor}>${r.insert}', target, r.labelEn, r.labelHe));
      _resolveNode(target, versions, contexts, options, out, baseLevel - 1 + (anchor.path.length - target.path.length),
          serviceFor(anchor, svc), Applicability.always, true);
    }
  }

  static final _mealBlessing = RegExp(r'birkat ha.?mazon|birchat ha.?mazon|birkas ha.?mazon|grace after meals|post meal blessing', caseSensitive: false);

  void _resolveLeaf(SchemaNode leaf, VersionSelection versions, DayContext ctx, ResolveOptions options,
      List<RenderItem> out, bool sectionExcluded) {
    // Birkat HaMazon after sunset: tonight's, with the ended day's
    // additions kept for a meal eaten mostly before sunset.
    DayContext? ended;
    final graph = corpus?.leaf(leaf.id)?.node;
    if (options.night != null && (graph != null ? graph.startsWith('birkat_hamazon') : _mealBlessing.hasMatch(leaf.en))) {
      ended = ctx;
      ctx = options.night!(ctx.service);
    }
    final (heInfo, heRaw) = versions.pick(versions.hebrew, leaf.path);
    final (trInfo, trRaw) = options.showTranslation || options.notesTranslation
        ? versions.pick(versions.translation, leaf.path)
        : (null, null);
    // Amud's own text, when it's the version picked for this leaf.
    final cl = corpus?.leaf(leaf.id);
    final fromCorpus = cl?.he != null && heInfo != null && heInfo.isCorpus;
    final List<Segment> he;
    var tr = const <Segment>[];
    List<Segment?>? trByHe;
    if (fromCorpus) {
      final cl = corpus!.leaf(leaf.id)!;
      he = _analysisCache.putIfAbsent('corpus|he|${leaf.id}', () => corpusSegments(cl.he!.segments, hebrew: true, labels: corpus!.labels));
      if (cl.en != null && trInfo != null && trInfo.isCorpus) {
        final en = _analysisCache.putIfAbsent('corpus|en|${leaf.id}', () => corpusSegments(cl.en!.segments, hebrew: false, labels: corpus!.labels));
        trByHe = alignedTranslation(cl.he!, cl.en!, en);
      } else if (trInfo != null) {
        tr = analyzed(trInfo, leaf, trRaw!);
      }
    } else {
      he = heInfo == null ? const <Segment>[] : analyzed(heInfo, leaf, heRaw!);
      tr = trInfo == null ? const <Segment>[] : analyzed(trInfo, leaf, trRaw!);
    }
    final aligned = trByHe != null || (he.isNotEmpty && tr.isNotEmpty && he.length == tr.length);

    final noted = _noted;
    void curated(Segment h) {
      final text = _normalized(h.html);
      for (var n = 0; n < curatedNotes.length; n++) {
        final c = curatedNotes[n];
        if (noted.contains(n) || (c.within != null && !c.within!.hasMatch(leaf.id)) || !c.anchor.hasMatch(text)) continue;
        if (_eval(Condition.parse(c.when), ctx) != Applicability.today) continue;
        noted.add(n);
        out.add(DynamicItem('cn:${leaf.id}:$n', 'note', {'en': c.en, 'he': c.he}));
      }
    }

    void emit(int i, Segment? h, Segment? t) {
      // A Hebrew instruction with no English line gets the corpus's
      // English rendering of it.
      if (t == null && h != null && h.en != null && trInfo != null) {
        t = Segment(ref: h.ref, html: h.en!, hebrew: false, kind: h.kind, runs: [TextRun(h.en!, RunKind.text)])
          // Written in the Hebrew line's `en`.
          ..line = h.line
          ..lastLine = h.lastLine
          ..rubric = h.rubric
          ..announces = h.announces
          ..followsPrevious = h.followsPrevious;
      }
      final primary = h ?? t!;
      if (options.conciseNotes) {
        if (h != null && h.kind == SegmentKind.prayer && !sectionExcluded) curated(h);
        // The app's notes stand in for the siddur's commentary and its
        // "if you forgot…" paragraphs.
        if (primary.kind == SegmentKind.note || (h ?? t)!.followsPrevious || (t?.followsPrevious ?? false)) return;
      }
      if (primary.kind == SegmentKind.note && !options.showNotes) return;
      if ((primary.kind == SegmentKind.instruction || primary.kind == SegmentKind.speaker) &&
          !options.showInstructions) {
        return;
      }
      final key = 's:${leaf.id}:${primary.ref}:${h == null ? 't' : (t == null ? 'h' : 'b')}';
      // Segment-level condition: prefer Hebrew analysis, fall back to the
      // translation's own rubric when unaligned or Hebrew has none.
      var rubric = h?.rubric ?? (aligned || h == null ? t?.rubric : null);
      // Either language may be the one that recognized the passage.
      // A section that is itself Birkas Kohanim (the kohanim's, on Yom Tov)
      // is what the reader opened, not an aside in it.
      final chazarah = fromCorpus
          ? (h?.chazarah ?? false)
          : !_birkatKohanimLeaf.hasMatch(leaf.en) && ((h?.chazarah ?? false) || (aligned && (t?.chazarah ?? false)));
      // At Mincha the chazzan says Birkas Kohanim only on a fast day; some
      // siddurim print it there without saying so.
      if (!fromCorpus && chazarah && rubric == null && ctx.service == Service.mincha) rubric = _fastDayOnly;
      // Prayer text and notes each have their own language choice.
      final prayer = primary.kind == SegmentKind.prayer;
      if (!(prayer ? options.showHebrew : options.notesHebrew)) h = null;
      if (!(prayer ? options.showTranslation : options.notesTranslation)) t = null;
      if (h == null && t == null) return;
      var ap = rubric == null ? Applicability.always : _eval(rubric.condition, ctx);
      if (ap == Applicability.today && _ordinary(rubric!.expression, ctx.service, ctx.il, ctx.minhagim) && !_justSwitched(rubric.expression, ctx)) ap = Applicability.always;
      // A circumstance the reader answered is no news to them: no "today" label.
      if (ap == Applicability.today && RegExp(r'\bif_').hasMatch(rubric!.expression)) ap = Applicability.always;
      // Nor is a line the corpus marks plain (the Daily Psalm).
      if (ap == Applicability.today && primary.unmarked) ap = Applicability.always;
      var labelEn = rubric?.labelEn, labelHe = rubric?.labelHe;
      // A line made only of conditional parts, none said today (Shabbat
      // Rosh Chodesh's "Retzei" with its leap-year phrase), isn't said.
      if (ap == Applicability.always && h != null && h.hasInlineConditions) {
        final said = [
          for (final r in h.runs)
            if (r.kind != RunKind.marker && r.html.replaceAll(RegExp(r'<[^>]*>'), '').trim().isNotEmpty) r
        ];
        if (said.isNotEmpty && said.every((r) => r.conditional && _runApplicability(r, ctx) == Applicability.notToday)) {
          ap = Applicability.notToday;
          labelEn = said.first.rubric!.labelEn;
          labelHe = said.first.rubric!.labelHe;
        }
      }
      // Not tonight's, but the day that just ended said it.
      var beforeSunset = false;
      if (ended != null && !sectionExcluded && ap == Applicability.notToday) {
        beforeSunset = rubric != null
            ? _eval(rubric.condition, ended) != Applicability.notToday
            : h != null && h.runs.any((r) => r.conditional && _runApplicability(r, ended!) != Applicability.notToday);
      }
      if (sectionExcluded) ap = Applicability.notToday;
      final isExcluded = ap == Applicability.notToday;
      // Hide means hidden, alternatives included; only a section opened
      // directly on a day it isn't said still shows, dimmed.
      final hide = options.excluded == ExcludedDisplay.hide && !sectionExcluded;
      if (isExcluded && hide && !beforeSunset) return;
      final runCtx = beforeSunset ? ended! : ctx;
      final heRuns = h == null ? null : _runs(h, runCtx, hide);
      final trRuns = t == null ? null : _runs(t, runCtx, hide);
      if (heRuns == null && trRuns == null) return;
      out.add(SegmentItem(
        key,
        leaf,
        heRuns,
        trRuns,
        primary.kind,
        ap,
        labelEn,
        labelHe,
        isExcluded,
        announces: (h ?? t)!.announces,
        option: (h ?? t)!.option,
        chazarah: chazarah || (!fromCorpus && h == null && !_birkatKohanimLeaf.hasMatch(leaf.en) && (t?.chazarah ?? false)),
        role: primary.role,
        voice: primary.voice,
        align: primary.align,
        fold: primary.fold,
        foldHe: primary.foldHe,
        select: primary.select,
        graphNode: primary.graphNode ?? (fromCorpus ? corpus?.leaf(leaf.id)?.node : null),
        gestures: primary.gestures,
        repeat: primary.repeat,
        beforeSunset: beforeSunset,
      ));
    }

    if (trByHe != null) {
      for (var i = 0; i < he.length; i++) {
        emit(i, he[i], trByHe[i]);
      }
    } else if (aligned) {
      for (var i = 0; i < he.length; i++) {
        emit(i, he[i], tr[i]);
      }
    } else {
      for (var i = 0; i < he.length; i++) {
        emit(i, he[i], null);
      }
      for (var i = 0; i < tr.length; i++) {
        // A rubric that couldn't be placed beside the Hebrew ("The
        // following three words…", "The chazan repeats:") would point at
        // nothing from after the whole text. Without its English lines
        // around it, leave it out; notes still read on their own.
        final pointer = tr[i].kind == SegmentKind.instruction || tr[i].kind == SegmentKind.speaker;
        if (pointer && he.isNotEmpty && !options.showTranslation) continue;
        emit(i, null, tr[i]);
      }
    }
  }

  Applicability _runApplicability(TextRun r, DayContext ctx) {
    if (r.rubric == null) return Applicability.always;
    final ap = _eval(r.rubric!.condition, ctx);
    if (ap == Applicability.today && r.unmarked) return Applicability.always;
    // As for a whole line: a circumstance the reader answered isn't news.
    if (ap == Applicability.today && RegExp(r'\bif_').hasMatch(r.rubric!.expression)) return Applicability.always;
    return ap == Applicability.today && _ordinary(r.rubric!.expression, ctx.service, ctx.il, ctx.minhagim) && !_justSwitched(r.rubric!.expression, ctx)
        ? Applicability.always
        : ap;
  }

  static final _seasonal = RegExp(r'^\s*(!?)\s*(mashivHaruach|moridHatal|talUmatar)\s*$');

  /// The seasonal wording ("Mashiv HaRuach", "ve'ten bracha") in the first 30
  /// days after it begins: ordinary by then, but easy to get wrong, so it
  /// stays highlighted.
  static bool _justSwitched(String expression, DayContext ctx) {
    final m = _seasonal.firstMatch(expression);
    if (m == null) return false;
    return switch ((m[1]!.isNotEmpty, m[2])) {
      (false, 'mashivHaruach') => ctx['freshMashivHaruach'],
      (false, 'moridHatal') => ctx['freshMoridHatal'],
      (false, 'talUmatar') => ctx['freshTalUmatar'],
      (true, 'talUmatar') => ctx['freshBracha'],
      // The summer wording, by the absence of the winter's (Sefard's Morid
      // HaTal): it begins at Pesach, as ve'ten bracha does.
      (true, 'mashivHaruach') => ctx['freshBracha'],
      _ => false,
    };
  }

  /// A condition that holds on an ordinary weekday ("!tishaBav", "!(cholHamoed
  /// && noTefillinCholHamoed)", "minyan"): when it holds it isn't news, so
  /// no "today" label. Judged by evaluating it on a plain weekday, with the
  /// reader's own customs: Shalom Rav at Maariv isn't news to one who always
  /// says it.
  static final _ordinaryCache = <String, bool>{};
  static bool _ordinary(String expression,
          [Service service = Service.shacharit, bool il = false, Minhagim minhagim = const Minhagim()]) =>
      _ordinaryCache.putIfAbsent('$service|$il|${minhagim.shalomRavMaariv}|$expression', () {
        // The seasonal wording is ordinary in its season, summer or winter:
        // only its first 30 days are pointed out (see [_justSwitched]).
        if (_seasonal.hasMatch(expression)) return true;
        // 13 Cheshvan 5786: a Tuesday with no occasion at all.
        // Only standing customs count, not the day's circumstances (a bris,
        // a house of mourning), which are news.
        final plain = DayContext(HDate(13, Months.cheshvan, 5786),
            il: il, service: service, minhagim: Minhagim(shalomRavMaariv: minhagim.shalomRavMaariv));
        return Condition.parse(expression).eval(plain.env);
      });

  /// Resolves inline runs; with [hide], phrases not said today are dropped
  /// and a segment left with no text returns null.
  ResolvedSegment? _runs(Segment s, DayContext ctx, [bool hide = false]) {
    final runs = <ResolvedRun>[
      for (final r in s.runs)
        ResolvedRun(
          r.html,
          r.kind == RunKind.marker,
          _runApplicability(r, ctx),
          r.rubric?.labelEn,
          r.rubric?.labelHe,
          option: r.option,
          role: r.role,
          gestures: r.gestures,
        ),
    ];
    if (!hide) return ResolvedSegment(s, runs);
    bool blank(ResolvedRun r) => r.html.replaceAll(RegExp(r'<[^>]*>'), '').trim().isEmpty;
    final kept = [for (final r in runs) if (r.applicability != Applicability.notToday) r];
    final hasText = kept.any((r) => !r.marker && !blank(r));
    return hasText ? ResolvedSegment(s, kept) : null;
  }
}
