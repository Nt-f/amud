import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'analytics.dart';
import 'hebrew_text.dart';
import 'l10n.dart';
import 'native.dart';

// --- Matching -----------------------------------------------------------------

final _marks = RegExp(r'[֑-ׇ]');
final _apostrophes = RegExp('[\'’‘`׳״"]');
final _punct = RegExp(r'''[^\p{L}\p{N}]+''', unicode: true);

/// Lower case, without nikud, te'amim, apostrophes ("Ma'ariv" → "maariv",
/// "ק״ש" → "קש") or other punctuation, words separated by single spaces.
String searchFold(String s) => s.replaceAll(_marks, '').replaceAll(_apostrophes, '').toLowerCase().replaceAll(_punct, ' ').trim();

/// A rough consonant key of each word, the same for a Hebrew word and the
/// ways people spell it in English letters, so transliterations match each
/// other and the Hebrew: Shacharit / Shacharis / שחרית, Birkat / Birchas /
/// ברכת, Hataras / Hatarat / התרת, Tefillah / Tefila / תפלה / תפילה.
String searchKey(String s) => searchFold(s).split(' ').map(_keyWord).join(' ');

/// Consonant classes: b/v/w and ב (and ו starting a word); ch/kh/k/c/q/h
/// and ח כ ק ה; tz/ts/z and צ ז; p/f/ph and פ; t/th and ת ט; s and ס; sh
/// and ש. Vowels, y, א, ע and vowel letters (י, a ו inside a word, a final
/// ה) go. Some classes match each other (see [_same]): t and s (Shabbat /
/// Shabbos), and ש, which may be a sin, s as well as sh (Sim / שים).
String _keyWord(String w) => w.isEmpty ? w : _dedupe(_isHebrew.hasMatch(w) ? _hebrewKey(w) : _latinKey(w));

final _isHebrew = RegExp('[א-ת]');

/// Double letters (Shabbos / Shabos, Sukkot / Sukot).
String _dedupe(String s) => s.replaceAllMapped(RegExp(r'(.)\1+'), (m) => m[1]!);

String _latinKey(String w) => w
    // A final h after a vowel is silent: Tefillah, Chanukah, Torah.
    .replaceAllMapped(RegExp(r'([aeiou])h$'), (m) => m[1]!)
    .replaceAll('sch', 'š')
    .replaceAll('sh', 'š')
    .replaceAll('tz', 'z')
    .replaceAll('ts', 'z')
    .replaceAll('ch', 'h')
    .replaceAll('kh', 'h')
    .replaceAll('ck', 'h')
    .replaceAll('ph', 'p')
    .replaceAll('th', 't')
    .replaceAll(RegExp('[kqc]'), 'h')
    .replaceAll('f', 'p')
    .replaceAll(RegExp('[vw]'), 'b')
    .replaceAll(RegExp('[aeiouy]'), '');

/// With [vav], a ו inside the word is a consonant (דוד, מצוה).
String _hebrewKey(String w, {bool vav = false}) {
  final out = StringBuffer();
  for (var i = 0; i < w.length; i++) {
    final c = w[i];
    final last = i == w.length - 1;
    out.write(switch (c) {
      'ב' => 'b',
      // A consonant only at the start of a word or doubled.
      'ו' => vav || i == 0 || (i + 1 < w.length && w[i + 1] == 'ו') ? 'b' : '',
      'ג' => 'g',
      'ד' => 'd',
      'ה' => last ? '' : 'h',
      'ח' || 'כ' || 'ך' || 'ק' => 'h',
      'ז' || 'צ' || 'ץ' => 'z',
      'ט' || 'ת' => 't',
      'ס' => 's',
      // Shin or sin: unpointed, either.
      'ש' => 'ŝ',
      'ל' => 'l',
      'מ' || 'ם' => 'm',
      'נ' || 'ן' => 'n',
      'פ' || 'ף' => 'p',
      'ר' => 'r',
      'א' || 'ע' || 'י' => '',
      _ => RegExp('[a-z0-9]').hasMatch(c) ? c : '',
    });
  }
  return out.toString();
}

/// Every key a word may have: its own, and for a Hebrew word also with a ו
/// inside it read as a consonant (דוד, מצוה) and without a prefix letter
/// (לדוד, בטבת, ובשבת).
List<String> _keyVariants(String w) {
  if (w.isEmpty) return const [];
  final out = <String>{};
  if (_isHebrew.hasMatch(w)) {
    void forms(String f, {bool loose = false}) {
      for (final k in [
        _dedupe(_hebrewKey(f)),
        if (f.length > 2 && f.substring(1, f.length - 1).contains('ו')) _dedupe(_hebrewKey(f, vav: true)),
      ]) {
        // Without its prefix, a word must still say something (not "שמים"
        // standing for "Shema").
        if (k.isNotEmpty && (!loose || k.length >= 3)) out.add(k);
      }
    }

    forms(w);
    if (w.length >= 4 && 'ובכלמהש'.contains(w[0])) forms(w.substring(1), loose: true);
    if (w.length >= 5 && w[0] == 'ו' && 'בכלמהש'.contains(w[1])) forms(w.substring(2), loose: true);
  } else {
    final k = _keyWord(w);
    if (k.isNotEmpty) out.add(k);
  }
  return out.toList();
}

/// An indexed word ending in a vowel (Asara, עשרה) is also found in the
/// construct, with a t or s added (Aseres, עשרת): as a whole word only, or
/// "shema" would find שמות.
List<String> _constructKeys(String w, List<String> keys) =>
    RegExp(r'([aeiou]h?|ה)$').hasMatch(w) ? [for (final k in keys) if (k.length >= 2) '${k}t'] : const [];

/// Whether consonant [a] and [b] may be the same sound, the [i]th of their
/// words. An Ashkenazi s for a tav comes after the first letter (Shabbos,
/// Aseres); a word starting with t is a tav (Torah, Teves).
bool _same(String a, String b, int i) => a == b || _alike.contains('$a$b') || i > 0 && (a == 's' && b == 't' || a == 't' && b == 's');
const _alike = {'sŝ', 'ŝs', 'šŝ', 'ŝš'};

/// Whether typed key [k] is [x] or, when [prefix] and three consonants or
/// more, starts it.
bool _keyMatch(String k, String x, {bool prefix = true}) {
  if (!prefix || k.length < 3 ? x.length != k.length : x.length < k.length) return false;
  for (var i = 0; i < k.length; i++) {
    if (!_same(k[i], x[i], i)) return false;
  }
  return true;
}

/// Kept for callers that only need Latin transliterations matched.
String searchSkeleton(String s) => searchKey(s);

/// Texts prepared once for matching many queries against (a search index).
class SearchTarget {
  final List<String> folded;
  final String _all;
  final List<String> _words;
  final List<String> _keys;

  /// Keys matched only as whole words (see [_constructKeys]).
  final List<String> _whole;

  factory SearchTarget(Iterable<String?> texts) {
    final folded = [
      for (final t in texts)
        if (t != null && t.isNotEmpty) searchFold(t),
    ].where((f) => f.isNotEmpty).toList();
    final words = [for (final f in folded) ...f.split(' ')];
    final keys = <String>{};
    final whole = <String>{};
    for (final w in words) {
      final k = _keyVariants(w);
      keys.addAll(k);
      whole.addAll(_constructKeys(w, k));
    }
    // Two words of a title typed as one: "tishabav" for Tisha B'Av.
    for (final f in folded) {
      final ws = f.split(' ');
      if (ws.length > 12) continue;
      for (var i = 1; i < ws.length; i++) {
        keys.addAll(_keyVariants('${ws[i - 1]}${ws[i]}'));
      }
    }
    return SearchTarget._(folded, folded.join(' | '), words, keys.toList(), whole.toList());
  }

  SearchTarget._(this.folded, this._all, this._words, this._keys, this._whole);
}

/// How many edits apart [a] and [b] are (a letter added, dropped, changed
/// or two swapped), counting no further than [max] + 1.
int _edits(String a, String b, int max) {
  if ((a.length - b.length).abs() > max) return max + 1;
  var prev2 = <int>[];
  var prev = [for (var j = 0; j <= b.length; j++) j];
  for (var i = 1; i <= a.length; i++) {
    final cur = [i, ...List.filled(b.length, 0)];
    var best = cur[0];
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      var d = [prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost].reduce((x, y) => x < y ? x : y);
      if (i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1] && prev2[j - 2] + 1 < d) d = prev2[j - 2] + 1;
      cur[j] = d;
      if (d < best) best = d;
    }
    if (best > max) return max + 1;
    prev2 = prev;
    prev = cur;
  }
  return prev[b.length];
}

/// What the user typed, prepared for matching.
class SearchQuery {
  final String raw;
  final List<String> _words;
  final List<List<String>> _k;
  final List<RegExp> _starts;

  factory SearchQuery(String raw) {
    final typed = searchFold(raw).split(' ').where((w) => w.isNotEmpty).toList();
    // A prefix letter typed apart joins the next word: "b teves", "ל דוד".
    final words = <String>[];
    for (var i = 0; i < typed.length; i++) {
      final w = typed[i];
      if (i + 1 < typed.length && w.length == 1 && RegExp('[bdhklmsuvובכלמהש]').hasMatch(w)) {
        typed[i + 1] = '$w${typed[i + 1]}';
        continue;
      }
      words.add(w);
    }
    return SearchQuery._(raw, words, [for (final w in words) _keyVariants(w)],
        [for (final w in words) RegExp('(?:^|[ |])${RegExp.escape(w)}')]);
  }

  SearchQuery._(this.raw, this._words, this._k, this._starts);

  bool get isEmpty => _words.isEmpty;

  /// How well [texts] match: 0 (starts with the query), 1 (each word starts
  /// a word), 2 (each word appears somewhere), 3 (a transliteration or the
  /// Hebrew it stands for), 4 (one typo in a longer word); null when they
  /// don't. Every word typed must match; the score is the loosest needed.
  int? score(Iterable<String?> texts) => scoreTarget(SearchTarget(texts));

  int? scoreTarget(SearchTarget t) {
    if (isEmpty) return 0;
    if (t.folded.isEmpty) return null;
    final phrase = _words.join(' ');
    if (t.folded.any((f) => f.startsWith(phrase))) return 0;
    var worst = 1;
    for (var i = 0; i < _words.length; i++) {
      final level = _wordLevel(i, t);
      if (level == null) return null;
      if (level > worst) worst = level;
    }
    return worst;
  }

  int? _wordLevel(int i, SearchTarget t) {
    final w = _words[i];
    if (_starts[i].hasMatch(t._all)) return 1;
    if (t._all.contains(w)) return 2;
    // A key needs enough consonants to mean something ("a" or "sh" alone
    // would match everything), and must start a word's key: "minyan" (mn)
    // shouldn't turn up inside "Zmanim" (zmnm). Two consonants are too few
    // to go on: then the whole word must match.
    final k = _k[i];
    // ("al" → "l", for על, has to be a whole word.)
    final enough = k.isNotEmpty && (k.first.length >= 2 || w.length >= 2);
    if (enough && k.any((q) => t._keys.any((x) => _keyMatch(q, x)) || t._whole.any((x) => _keyMatch(q, x, prefix: false)))) return 3;
    // A typo, in a word long enough to be sure what was meant: one in five
    // letters or more, two in nine or more ("tehillim" isn't "tefillin"). (Not in the consonant keys:
    // one letter there joins unrelated words, like "bentching" and
    // "blessing".)
    if (w.length >= 5) {
      final max = w.length >= 9 ? 2 : 1;
      for (final x in t._words) {
        if (x.length < 4) continue;
        if (_edits(w, x, max) <= max || (x.length > w.length && _edits(w, x.substring(0, w.length), max) <= max)) return 4;
      }
    }
    return null;
  }

  bool matches(Iterable<String?> texts) => score(texts) != null;

  /// Where the query's first word appears in [text] (nikud and te'amim
  /// ignored), as an index into [text] itself, for showing a snippet; -1
  /// if it doesn't.
  int indexIn(String text) {
    if (isEmpty) return -1;
    // The text without marks, and where each of its characters came from.
    final plain = StringBuffer();
    final from = <int>[];
    for (var i = 0; i < text.length; i++) {
      final c = text[i];
      if (isHebrewMark(c)) continue;
      plain.write(c == '׀' ? ' ' : c);
      from.add(i);
    }
    final at = plain.toString().toLowerCase().indexOf(_words.first);
    return at < 0 || at >= from.length ? -1 : from[at];
  }
}

/// The search text of each page, so it survives switching tabs.
final pageSearchProvider = StateProvider.family<String, String>((ref, page) => '');

// --- In-place filtering -------------------------------------------------------

/// Filters the [AdaptiveSection]s below it (Settings): rows whose title and
/// subtitle don't match [query] are hidden, and sections with none left.
class ListFilter extends InheritedWidget {
  final SearchQuery query;
  const ListFilter({super.key, required this.query, required super.child});

  static SearchQuery? of(BuildContext context) {
    final q = context.dependOnInheritedWidgetOfExactType<ListFilter>()?.query;
    return q == null || q.isEmpty ? null : q;
  }

  @override
  bool updateShouldNotify(ListFilter old) => old.query.raw != query.raw;
}

// --- Widgets --------------------------------------------------------------------

/// The search bar at the top of a page, bound to [pageSearchProvider].
class PageSearchBar extends ConsumerStatefulWidget {
  final String page;
  final String hint;

  /// On Home's sky: white, in a field a shade darker than the sky.
  final bool onSky;
  const PageSearchBar({super.key, required this.page, required this.hint, this.onSky = false});

  /// Height to reserve under an app bar.
  static const height = 64.0;

  @override
  ConsumerState<PageSearchBar> createState() => _PageSearchBarState();
}

class _PageSearchBarState extends ConsumerState<PageSearchBar> {
  late final TextEditingController _controller;

  Timer? _logTimer;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: ref.read(pageSearchProvider(widget.page)));
  }

  @override
  void dispose() {
    _logTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  /// Logs that a search was made once typing pauses (its length, never
  /// the text).
  void _log(String v) {
    _logTimer?.cancel();
    if (v.trim().length < 2) return;
    _logTimer = Timer(const Duration(seconds: 2), () => analytics.event('search', {'length': v.trim().length, 'page': widget.page}));
  }

  @override
  Widget build(BuildContext context) {
    // Set from elsewhere (a search handed over from Home).
    ref.listen(pageSearchProvider(widget.page), (_, v) {
      if (v != _controller.text) _controller.text = v;
    });
    if (useNativeControls) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: NativeSearchField(
          // UIKit's field keeps the colours it was made with.
          key: ValueKey((widget.onSky, Theme.of(context).brightness)),
          text: ref.watch(pageSearchProvider(widget.page)),
          hint: widget.hint,
          onDark: widget.onSky,
          onChanged: (v) {
            ref.read(pageSearchProvider(widget.page).notifier).state = v;
            _log(v);
          },
        ),
      );
    }
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: SearchBar(
        controller: _controller,
        hintText: widget.hint,
        elevation: const WidgetStatePropertyAll(0),
        backgroundColor: WidgetStatePropertyAll(widget.onSky ? Colors.black.withValues(alpha: 0.24) : theme.colorScheme.surfaceContainerHigh),
        textStyle: widget.onSky ? WidgetStatePropertyAll(theme.textTheme.bodyLarge?.copyWith(color: Colors.white)) : null,
        hintStyle: widget.onSky ? WidgetStatePropertyAll(theme.textTheme.bodyLarge?.copyWith(color: Colors.white.withValues(alpha: 0.88))) : null,
        constraints: const BoxConstraints(minHeight: 48, maxHeight: 48),
        leading: Icon(Icons.search, color: widget.onSky ? Colors.white : null),
        trailing: [
          if (_controller.text.isNotEmpty)
            NativeIconButton(
              tooltip: context.tr('Clear'),
              icon: const Icon(Icons.close),
              onPressed: () {
                _controller.clear();
                ref.read(pageSearchProvider(widget.page).notifier).state = '';
              },
            ),
        ],
        onChanged: (v) {
          setState(() {});
          ref.read(pageSearchProvider(widget.page).notifier).state = v;
          _log(v);
        },
      ),
    );
  }
}

/// A search result: where it leads and how it's shown.
class SearchHit {
  final IconData icon;
  final String title;
  final String? subtitle;

  /// The title is Hebrew (for the font and direction).
  final bool hebrewTitle;

  /// How well it matched (see [SearchQuery.score]): lower is better.
  final int score;

  /// Orders hits that matched equally well: lower first.
  final int rank;
  final void Function(BuildContext context) open;

  /// What analytics records for this hit instead of [title], for titles
  /// that carry what the user typed.
  final String? logAs;
  const SearchHit(
      {required this.icon, required this.title, this.subtitle, this.hebrewTitle = false, this.score = 0, this.rank = 0, required this.open, this.logAs});
}

/// Results under headings, best first within each group.
class SearchResults extends StatelessWidget {
  final List<(String heading, List<SearchHit> hits)> groups;
  final String? hebrewFont;

  /// Shown when nothing matched.
  final String query;
  const SearchResults({super.key, required this.groups, required this.query, this.hebrewFont});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // The group with the best match first, so a close match in another
    // siddur isn't listed under a loose one in yours ("bris" finding
    // "Verses of praise"); groups that match equally well keep their order.
    int best(List<SearchHit> hits) => hits.map((h) => h.score).reduce((a, b) => a < b ? a : b);
    final shown = [
      for (final (i, g) in [for (final g in groups) if (g.$2.isNotEmpty) g].indexed) (i, g),
    ]..sort((a, b) => switch (best(a.$2.$2).compareTo(best(b.$2.$2))) { 0 => a.$1.compareTo(b.$1), final c => c });
    if (shown.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(32),
        child: Text(context.tr('Nothing found for “{q}”', {'q': query}),
            textAlign: TextAlign.center, style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.outline)),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (_, (heading, hits)) in shown) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
          child: Text(heading, style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary)),
        ),
        for (final h in (hits.toList()..sort((a, b) => switch (a.score.compareTo(b.score)) { 0 => a.rank.compareTo(b.rank), final c => c })))
          ListTile(
            leading: Icon(h.icon),
            title: Text(h.title,
                textDirection: h.hebrewTitle ? TextDirection.rtl : null,
                style: h.hebrewTitle ? TextStyle(fontFamily: hebrewFont, fontSize: 17) : null),
            subtitle: h.subtitle == null ? null : Text(h.subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis),
            onTap: () {
              analytics.event('search_result', {'group': heading, 'title': h.logAs ?? h.title});
              h.open(context);
            },
          ),
      ],
    ]);
  }
}
