import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:siddur_engine/siddur_engine.dart';

import '../../core/l10n.dart';
import '../../core/providers.dart';
import '../../core/settings.dart';
import '../../core/titles.dart';
import '../tehillim/tehillim_data.dart';
import '../tehillim/tehillim_reader.dart';
import 'prayer_catalog.dart';
import 'reader_screen.dart';
import 'today_plan.dart';
import '../../core/native.dart';

/// Prayers that go with a section, by topic (whatever the day), for
/// the links under it.
final _related = <(RegExp, List<String>)>[
  (RegExp(r'birkat ha.?mazon|birchat ha.?mazon|birchas ha.?mazon|grace after|post meal', caseSensitive: false), ['meeinShalosh', 'brachot']),
  (RegExp(r'birkat hanehenin|blessings on (?:foods|enjoyments|pleasures)|before eating|berakha acharona', caseSensitive: false), ['birkat', 'meeinShalosh']),
  (RegExp(r'kiddush|shabbat evening|shabbos in the home|zemir', caseSensitive: false), ['birkat']),
  (RegExp(r'candle lighting', caseSensitive: false), ['kabbalatShabbat', 'kiddushShabbat']),
  (RegExp(r'kabbal[ae][ts] shabb', caseSensitive: false), ['candles', 'kiddushShabbat']),
  (RegExp(r'havdal', caseSensitive: false), ['kiddushLevana']),
  (RegExp(r'hosha|lulav|hallel', caseSensitive: false), ['lulav', 'hallel', 'hoshanot']),
  (RegExp(r'sukk|ushpiz', caseSensitive: false), ['sukkah', 'ushpizin', 'lulav']),
  (RegExp(r'chanuk|hanuk', caseSensitive: false), ['hallel']),
  (RegExp(r'selich|selih|avinu malk', caseSensitive: false), ['avinuMalkeinu', 'selichot']),
  (RegExp(r'levana|new moon', caseSensitive: false), ['havdalah']),
];

/// Prayers found outside the siddur's text (a screen of the app).
const _routes = {
  'meeinShalosh': ("Me'ein Shalosh", 'מעין שלוש', '/meein-shalosh'),
};

/// The sections before and after [node] as read in order: in today's
/// davening, the previous and next parts of the day's services (Hallel
/// after the Amidah on Rosh Chodesh); otherwise the siddur's own order.
/// [also] is what's said with it today but printed elsewhere. [ended] is
/// the service of today's davening this section ends, if it ends one.
({PrayerRef? prev, PrayerRef? next, PlanService? nextService, PlanService? ended, List<PlanEntry> also}) prayerNeighbors(
    WidgetRef ref, String book, SchemaNode node) {
  final date = ref.watch(readerDaytimeDateProvider).abs();
  final plan = ref.watch(todayPlanProvider(date)).value;
  PrayerRef? prev, next;
  PlanService? nextService, ended;
  final also = <PlanEntry>[];
  var inPlan = false;
  final siblings = node.parent?.children ?? const <SchemaNode>[];
  final i = siblings.indexOf(node);
  if (plan != null) {
    final entries = plan.entries;
    final at = locateInPlan(plan, book, node);
    PlanEntry? first, last;
    inPlan = at.covered.isNotEmpty || at.within != null;
    if (at.covered.isNotEmpty) {
      first = at.covered.first;
      last = at.covered.last;
      // Read straight through, the service leaves out what comes from
      // elsewhere (the Lulav blessing, the day's Hoshana): link to it.
      final svc = plan.serviceOf(at.covered.first);
      if (at.covered.length > 1 && svc != null) also.addAll(svc.entries.where((e) => e.extra && !at.covered.contains(e)));
    } else if (at.within != null) {
      // A part of a section: its neighboring parts, then the neighboring
      // sections.
      final within = '${at.within!.node.id}/';
      if (i >= 0 && i + 1 < siblings.length && siblings[i + 1].id.startsWith(within)) {
        next = PrayerRef(book, siblings[i + 1]);
      } else {
        last = at.within;
      }
      if (i > 0 && siblings[i - 1].id.startsWith(within)) {
        prev = PrayerRef(book, siblings[i - 1]);
      } else {
        first = at.within;
      }
    }
    bool skip(PlanEntry e) => at.covered.contains(e) || also.contains(e);
    if (last != null) {
      final after = entries.skip(entries.indexOf(last) + 1).where((e) => !skip(e));
      final from = plan.serviceOf(last);
      if (after.isNotEmpty) {
        next = after.first.ref;
        final to = plan.serviceOf(after.first);
        if (to != null && to != from) nextService = to;
      }
      if (from != null && (after.isEmpty || plan.serviceOf(after.first) != from)) ended = from;
    }
    if (first != null) {
      final before = entries.take(entries.indexOf(first)).where((e) => !skip(e));
      if (before.isNotEmpty) prev = before.last.ref;
    }
  }
  // Outside today's davening: the siddur's own order.
  if (!inPlan && i >= 0) {
    if (i + 1 < siblings.length) next = PrayerRef(book, siblings[i + 1]);
    if (i > 0) prev = PrayerRef(book, siblings[i - 1]);
  }
  return (prev: prev, next: next, nextService: nextService, ended: ended, also: also);
}

/// Links under a section of the reader: what comes next in today's
/// davening (Hallel after the Amidah on Rosh Chodesh, the day's Hoshana
/// after Musaf), what else is said today with it, and prayers that go
/// with it. Outside today's davening, the next section of the siddur.
class RelatedPrayers extends ConsumerWidget {
  final String book;
  final SchemaNode node;
  final bool standalone;
  const RelatedPrayers({super.key, required this.book, required this.node, required this.standalone});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final date = ref.watch(readerDaytimeDateProvider).abs();
    final day = ref.watch(dayContextProvider((date, Service.shacharit)));
    final night = ref.watch(dayContextProvider((date, Service.maariv)));
    final theme = Theme.of(context);

    final around = prayerNeighbors(ref, book, node);
    final next = around.next;
    final nextService = around.nextService == null ? null : context.prayerTitle(s, around.nextService!.en, around.nextService!.he);
    final also = around.also;
    // After davening (Shacharit, or Musaf when it follows), today's
    // Tehillim.
    final davened = around.ended?.key;
    final tehillim = const {'shacharit', 'musaf', 'mincha', 'maariv', 'shabbatEve'}.contains(davened) &&
            around.nextService?.key != 'musaf'
        ? monthlyPortion(ref.watch(readerDaytimeDateProvider))
        : null;

    // Prayers that go with this one, when they're said today (or aren't
    // tied to a day).
    bool relevant(String k) {
      final item = catalogItem(k);
      return _routes.containsKey(k) || (item != null && (item.when == null || itemTime(item, day, night) != ItemTime.none));
    }

    final related = <String>{
      for (final (re, keys) in _related)
        if (re.hasMatch(node.id))
          for (final k in keys)
            if (relevant(k)) k,
    };
    final links = <Widget>[];
    for (final k in related) {
      final route = _routes[k];
      if (route != null) {
        links.add(_chip(context, context.prayerTitle(s, route.$1, route.$2), () => context.push(route.$3)));
        continue;
      }
      final r = ref.watch(prayerRefProvider(k)).value;
      final item = catalogItem(k)!;
      if (r == null || (r.book == book && (r.node == node || r.id.startsWith('${node.id}/') || node.id.startsWith('${r.id}/')))) continue;
      if (also.any((e) => e.book == r.book && e.node == r.node) || (next != null && next.book == r.book && next.node == r.node)) continue;
      links.add(_chip(context, context.prayerTitle(s, item.en, item.he), () => context.push(readerPath(r.book, r.id, standalone: standalone))));
    }

    String title(SchemaNode n) => context.prayerTitle(s, n.en, n.he);
    final nextRef = next;
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (nextRef != null)
          NativeButton.tonalIcon(
            // Replaces this page in the browser history too, so back returns
            // to where the reading started rather than the previous section.
            onPressed: () => Router.neglect(context, () => context.pushReplacement(readerPath(nextRef.book, nextRef.id, standalone: standalone))),
            icon: const Icon(Icons.arrow_forward),
            label: Text(
              nextService == null
                  ? context.tr('Next: {title}', {'title': title(nextRef.node)})
                  : context.tr('Next: {title}', {'title': '$nextService · ${title(nextRef.node)}'}),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        if (tehillim != null) ...[
          const SizedBox(height: 12),
          NativeButton.outlinedIcon(
            onPressed: () => context.push(tehillimReadPath(tehillim)),
            icon: const Icon(Icons.menu_book_outlined),
            label: Text(context.tr("Today's Tehillim: {range}", {'range': tehillim.rangeLabel})),
          ),
        ],
        if (also.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(context.tr('Also today'), style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in also)
              _chip(context, e.added ? context.prayerTitle(s, e.addedEn ?? e.node.en, e.addedHe ?? e.node.he) : title(e.node),
                  () => context.push(readerPath(e.book, e.node.id, standalone: standalone))),
          ]),
        ],
        if (links.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(context.tr('Related prayers'), style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: links),
        ],
      ]),
    );
  }

  Widget _chip(BuildContext context, String label, VoidCallback onTap) =>
      NativeChip(icon: Icons.north_east, iconSize: 16, label: label, onPressed: onTap);
}
