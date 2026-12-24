import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/glass.dart';
import '../../core/settings.dart';
import '../../core/titles.dart';
import 'prayer_catalog.dart';

/// Key points of a service to jump to, matched on section titles (first
/// match wins, so "Musaf Amidah" is Musaf, not Shemoneh Esrei).
const keyPoints = [
  ('Pesukei DeZimra', 'פסוקי דזמרה', r'pesukei d.{0,2}zimr'),
  ('Shema', 'שמע', r'shema'),
  ('Musaf', 'מוסף', r'mus+af'),
  ('Shemoneh Esrei', 'שמונה עשרה', r'^(?!post)(?:the )?amid|shemoneh esre|^magen avot|^magein avos'),
  ('Hallel', 'הלל', r'^hallel'),
  ('Avinu Malkeinu', 'אבינו מלכנו', r'^avinu malk'),
  ('Tachanun', 'תחנון', r'ta(?:c)?h(?:a)?n(?:u)?n'),
  ('Torah reading', 'קריאת התורה', r'torah reading|reading of the torah|kriat ha.?torah|removing the torah'),
  ('Aleinu', 'עלינו', r'^al(?:e|i|ei)nu'),
  ('Candle lighting', 'הדלקת נרות', r'candle'),
  ('Kabbalat Shabbat', 'קבלת שבת', r'kabbal'),
  ('Kiddush Levana', 'קידוש לבנה', r'kiddush levan|blessing of the (?:new )?moon|birkat ha.?levana'),
  ('Kiddush', 'קידוש', r'kiddush'),
  ('Havdalah', 'הבדלה', r'havdal'),
  ('Sefirat HaOmer', 'ספירת העומר', r'sefir[ao][ts]? ha.?omer|counting (?:of )?the omer|^omer'),
];

/// The key point a section title is, if any.
(String, String)? keyPointFor(String title) {
  for (final (en, he, re) in keyPoints) {
    if (RegExp(re, caseSensitive: false).hasMatch(title)) return (en, he);
  }
  return null;
}

/// Picks the jump bar's places from a service's headings, in order, at a
/// [JumpDetail]:
///
/// - [JumpDetail.keyPoints]: the first heading of each [keyPoints] kind.
/// - [JumpDetail.parts]: each part of the service (a heading right under its
///   title: Pesukei DeZimra, the Amidah, Aleinu), and the key points inside
///   them by their own name (Shema in the blessings of the Shema, Tachanun
///   after the Amidah). A key point named like the part it is (the Torah
///   reading) isn't listed twice, nor a part inside an addition for today
///   (the Amidah in Musaf), and a Kaddish isn't a part.
/// - [JumpDetail.sections]: each section and the sections in it, two levels
///   deep (each psalm and blessing), not the pieces inside those (each
///   passage of the Korbanot, each step of taking out the Torah).
///
/// Additions for today (Hallel on Rosh Chodesh) are listed at every detail
/// above key points. Feed it the headings in book order; it remembers what
/// it has listed.
class JumpPicker {
  final JumpDetail detail;
  JumpPicker(this.detail);

  final _seen = <String>{};
  bool _any = false;

  /// The place for a heading titled [en]/[he] at [level] (0 is the title of
  /// what's open, 1 a part of it) that starts at [row], or null if it isn't
  /// one at this detail. [leaf] is a heading with no sections under it;
  /// [inserted] marks an addition for today.
  JumpPoint? pick(String en, String he, {required int level, required bool leaf, required int row, bool inserted = false}) {
    if (en.trim().isEmpty) return null;
    final point = keyPointFor(en);
    switch (detail) {
      case JumpDetail.keyPoints:
        // The title itself counts when it holds sections (Musaf's page).
        if (!inserted && level == 0 && leaf) return null;
        if (point == null || !_seen.add(point.$1)) return null;
        return _add(JumpPoint(point.$1, point.$2, row: row));
      case JumpDetail.parts:
        if (!inserted && level <= 0) return null;
        if (inserted || level == 1) {
          // Each Kaddish between the parts is a stop, not a part.
          if (!inserted && _kaddish.hasMatch(en)) return null;
          // An addition for today is its key point (Musaf for Rosh Chodesh
          // is Musaf), so the part inside it (Musaf's Amidah) isn't another.
          if (!inserted && point != null && _seen.contains(point.$1)) return null;
          if (point != null && (inserted || _same(point.$1, en))) _seen.add(point.$1);
          return _add(JumpPoint(en, he, row: row));
        }
        // Inside a part, only a section that is the key point (Shema), not
        // one that mentions it (First Blessing before Shema).
        if (point == null || !_startsWith(point.$1, en) || !_seen.add(point.$1)) return null;
        return _add(JumpPoint(point.$1, point.$2, row: row));
      case JumpDetail.sections:
        if (!inserted && (level <= 0 || level > 2)) return null;
        // A part of the service (Pesukei DeZimra, not a psalm in it) is set
        // off from the sections before it.
        final part = _any && !inserted && level == 1 && !leaf;
        return _add(JumpPoint(en, he, row: row, part: part));
    }
  }

  JumpPoint _add(JumpPoint p) {
    _any = true;
    return p;
  }

  static final _kaddish = RegExp('kaddish', caseSensitive: false);

  /// Whether [title] begins with the [keyPoints] entry named [en].
  static bool _startsWith(String en, String title) {
    for (final (name, _, re) in keyPoints) {
      if (name == en) return RegExp(re, caseSensitive: false).firstMatch(title)?.start == 0;
    }
    return false;
  }

  static bool _same(String a, String b) => a.toLowerCase().replaceAll(RegExp('[^a-z]'), '') == b.toLowerCase().replaceAll(RegExp('[^a-z]'), '');
}

/// A place in the reader's list ([row]), or a part of today's davening
/// printed elsewhere ([elsewhere], which opens it). With every section in
/// the bar, [part] marks where a new part of the service begins (Pesukei
/// DeZimra after the morning blessings), set off by a divider.
class JumpPoint {
  final String en;
  final String he;
  final int? row;
  final PrayerRef? elsewhere;
  final bool part;
  const JumpPoint(this.en, this.he, {this.row, this.elsewhere, this.part = false});
}

/// Chips under the reader's title that jump to the service's key points.
/// The chip of the part on screen stays marked and in view.
class ReaderJumpBar extends ConsumerStatefulWidget {
  final List<JumpPoint> points;
  final int active;
  final ValueChanged<JumpPoint> onTap;
  const ReaderJumpBar({super.key, required this.points, required this.active, required this.onTap});

  @override
  ConsumerState<ReaderJumpBar> createState() => _ReaderJumpBarState();
}

class _ReaderJumpBarState extends ConsumerState<ReaderJumpBar> {
  List<GlobalKey> _keys = [];

  @override
  void didUpdateWidget(ReaderJumpBar old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final c = widget.active >= 0 && widget.active < _keys.length ? _keys[widget.active].currentContext : null;
        if (c != null) Scrollable.ensureVisible(c, alignment: 0.5, duration: const Duration(milliseconds: 200));
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider);
    final theme = Theme.of(context);
    if (_keys.length != widget.points.length) _keys = [for (final _ in widget.points) GlobalKey()];
    final hebrew = context.prayerTitleIsHebrew(s);
    return Material(
      color: glassStrip(context, theme.colorScheme.surface),
      child: SizedBox(
        height: 48,
        // Every chip is built (not lazily), so any can be scrolled into view.
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: Row(children: [
            for (final (i, p) in widget.points.indexed) ...[
              if (p.part)
                Container(
                    width: 1, height: 20, margin: const EdgeInsets.symmetric(horizontal: 6), color: theme.colorScheme.outlineVariant),
              Padding(
                key: _keys[i],
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: ChoiceChip(
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  avatar: p.elsewhere == null ? null : Icon(Icons.north_east, size: 14, color: theme.colorScheme.primary),
                  label: Text(context.prayerTitle(s, p.en, p.he), style: TextStyle(fontFamily: hebrew ? s.hebrewFont : null)),
                  selected: p.row != null && i == widget.active,
                  onSelected: (_) => widget.onTap(p),
                ),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}
