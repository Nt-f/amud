import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:hebcal/hebcal.dart';
import 'package:siddur_engine/siddur_engine.dart';

import '../../core/l10n.dart';
import '../../core/adaptive.dart';
import '../../core/providers.dart';
import '../../core/search.dart';
import '../../core/settings.dart';
import '../../core/split_row.dart';
import '../../core/theme.dart';
import '../../core/titles.dart';
import '../search/search_sources.dart';
import 'book_kind.dart';
import 'prayer_catalog.dart';
import 'reader_screen.dart';
import 'siddur_providers.dart';
import '../home/today.dart';
import 'today_summary.dart';
import 'day_guide_screen.dart';
import 'siddur_print.dart';
import '../../core/glass.dart';
import '../../core/native.dart';

/// Siddur tab: today's services for the default nusach plus all books.
class LibraryScreen extends ConsumerWidget {
  /// Optional shortcut key (e.g. `shacharit`, `omer`) to jump straight in.
  final String? section;
  const LibraryScreen({super.key, this.section});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final manifest = ref.watch(manifestProvider);
    final defaultBook = ref.watch(defaultBookProvider);
    final theme = Theme.of(context);

    if (section != null && defaultBook.hasValue) {
      final root = ref.watch(bookIndexProvider(defaultBook.value!));
      if (root.hasValue) {
        final date = ref.read(readerDaytimeDateProvider).abs();
        final id = findSectionOn(root.value!, section!, (svc) => ref.read(dayContextProvider((date, svc))));
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!context.mounted) return;
          // Replace the `?section=` history entry, or going back from the
          // reader would land on it and jump straight back in.
          Router.neglect(context, () => context.go('/siddur'));
          if (id != null) context.push(readerPath(defaultBook.value!, id));
        });
      }
    }

    final query = SearchQuery(ref.watch(pageSearchProvider('siddur')));
    return Scaffold(
      extendBodyBehindAppBar: isLiquidGlass,
      appBar: GlassAppBar(
        large: true,
        title: Text(context.tr('Siddur')),
        actions: [
          NativeIconButton(tooltip: context.tr('Siddur for a date'), icon: const Icon(Icons.event_note), onPressed: () => openDayGuide(context, ref.read(readerDaytimeDateProvider))),
          NativeIconButton(tooltip: context.tr('Print siddur'), icon: const Icon(Icons.print), onPressed: () => openSiddurPrint(context, ref.read(readerDaytimeDateProvider))),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(PageSearchBar.height),
          child: PageSearchBar(page: 'siddur', hint: context.tr('Search prayers')),
        ),
      ),
      body: Builder(builder: (context) => manifest.when(
        loading: adaptiveProgress,
        error: (e, _) => Center(child: Text('$e')),
        data: (m) => !query.isEmpty
            ? ListView(padding: pagePadding(context, const EdgeInsets.only(bottom: 32)), children: [
                SearchResults(
                  query: query.raw,
                  hebrewFont: ref.watch(settingsProvider).hebrewFont,
                  groups: [...siddurResults(context, ref, query), (context.tr('Pages'), pageResults(context, query))],
                ),
              ])
            : ListView(padding: pagePadding(context, const EdgeInsets.only(bottom: 32)), children: [
          if (defaultBook.hasValue) _TodayServices(book: defaultBook.value!),
          const _Contents(),
          _Books(books: m.books, defaultBook: defaultBook.value),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              context.tr("Texts from {source}, bundled for offline use. Each version's license and source are shown under Text versions.", {'source': m.source}),
              style: theme.textTheme.bodySmall,
            ),
          ),
        ]),
      )),
    );
  }
}

/// One of the page's sheets of paper, no wider than reads well.
class _Sheet extends StatelessWidget {
  final Widget child;
  const _Sheet({required this.child});

  static const maxWidth = 1080.0;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: maxWidth),
            child: Card(clipBehavior: Clip.antiAlias, child: child),
          ),
        ),
      );
}

/// A line of the contents: a prayer's English name at the start and its
/// Hebrew at the end, as a siddur's contents page sets them.
class _Entry extends StatelessWidget {
  final String en;
  final String he;

  /// Null while the prayer is still being looked up.
  final VoidCallback? onTap;

  /// Under the name: when it's said, what's in it.
  final Widget? note;

  /// Said today and not on an ordinary day.
  final bool today;

  /// A line above, apart from the entry before.
  final bool rule;
  final Widget? trailing;
  const _Entry({required this.en, required this.he, required this.onTap, this.note, this.today = false, this.rule = true, this.trailing});

  static const side = 20.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = today ? theme.colorScheme.tertiary : theme.colorScheme.onSurface;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (rule) Divider(height: 1, indent: side, endIndent: side, color: theme.colorScheme.outlineVariant.withValues(alpha: 0.55)),
      InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 50),
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(side, 8, trailing == null ? side : 8, 8),
            child: Row(children: [
              Expanded(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  PrayerTitleText(
                    en,
                    he,
                    gap: 16,
                    fitWords: true,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    enStyle: theme.textTheme.bodyLarge?.copyWith(color: color, fontWeight: today ? FontWeight.w600 : FontWeight.w500, letterSpacing: 0),
                    heStyle: theme.textTheme.titleLarge?.copyWith(color: color, fontWeight: FontWeight.w400, height: 1.3, letterSpacing: 0),
                  ),
                  ?note,
                ]),
              ),
              ?trailing,
            ]),
          ),
        ),
      ),
    ]);
  }
}

/// A heading over a group of the contents' lines.
class _GroupName extends StatelessWidget {
  final String text;
  const _GroupName(this.text);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(_Entry.side, 20, _Entry.side, 6),
      child: Text(context.tr(text), style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
    );
  }
}

/// Today: the three services (the one for this time of day marked), the
/// day's other prayers, and what changes in davening today.
class _TodayServices extends ConsumerWidget {
  final String book;
  const _TodayServices({required this.book});

  static const _services = [
    ('shacharit', 'Shacharit', 'שחרית'),
    ('mincha', 'Mincha', 'מנחה'),
    ('maariv', 'Maariv', 'ערבית'),
  ];

  /// Said only on some days: shown then.
  static const _more = [
    ('omer', 'Sefirat HaOmer', 'ספירת העומר'),
    ('hallel', 'Hallel', 'הלל'),
    ('kiddushLevana', 'Kiddush Levana', 'קידוש לבנה'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final root = ref.watch(bookIndexProvider(book));
    final date = ref.watch(readerDaytimeDateProvider);
    final picked = ref.watch(readerDateProvider) != null;
    final ctx = ref.watch(dayContextProvider((date.abs(), Service.shacharit)));
    final night = ref.watch(dayContextProvider((date.abs(), Service.maariv)));
    final theme = Theme.of(context);
    final colors = SiddurColors.of(context);
    final s = ref.watch(settingsProvider);
    if (!root.hasValue) return const SizedBox(height: 120, child: Center(child: NativeSpinner()));

    final today = {
      'omer': ctx['omer'] || night['omer'],
      'hallel': ctx['hallel'],
      'kiddushLevana': ctx['kiddushLevana'],
    };
    final current = picked ? null : currentServiceKey(ref.watch(todaySnapshotProvider));
    final changes = summarizeDay(ctx, ref.watch(dayContextProvider((date.abs(), Service.mincha))), night);
    final added = [for (final c in changes) if (c.kind == ChangeKind.add) context.prayerTitle(s, c.en, c.he)];
    final omitted = [for (final c in changes) if (c.kind == ChangeKind.omit) context.prayerTitle(s, c.en, c.he)];
    final labels = context.uiLanguage == UiLanguage.en ? ctx.labels.map(context.term).toList() : ctx.labelsHe;
    final bookTitle = context.prayerTitle(s, book, ref.watch(bookProvider(book)).value?.heTitle ?? book);
    final quiet = theme.colorScheme.onSurfaceVariant;

    return _Sheet(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(_Entry.side, 16, _Entry.side, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SplitRow(crossAxisAlignment: CrossAxisAlignment.center, children: [
              Text(picked ? date.render(context.hebcalLocale) : context.tr('Today'), style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
              // Everything in the siddur davened from.
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => context.push('/siddur/book/${Uri.encodeComponent(book)}'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Flexible(
                      child: Text(bookTitle,
                          style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.primary, fontWeight: FontWeight.w600, fontFamily: context.prayerTitleIsHebrew(s) ? s.hebrewFont : null)),
                    ),
                    Icon(Icons.chevron_right, size: 20, color: theme.colorScheme.primary),
                  ]),
                ),
              ),
            ]),
            if (labels.isNotEmpty) Text(labels.join(', '), style: theme.textTheme.bodyMedium?.copyWith(color: quiet)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: LayoutBuilder(builder: (context, c) {
            final lines = [
              for (final (key, en, he) in _services) _ServiceLine(sectionKey: key, en: en, he: he, date: date.abs(), now: key == current),
            ];
            // Side by side on a wide screen.
            if (c.maxWidth < 640) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: lines);
            return Row(spacing: 8, children: [for (final l in lines) Expanded(child: l)]);
          }),
        ),
        const SizedBox(height: 8),
        for (final (i, (key, en, he)) in _more.where((m) => today[m.$1]!).indexed)
          _SectionEntry(sectionKey: key, en: en, he: he, date: date.abs(), rule: i > 0),
        if (added.isNotEmpty || omitted.isNotEmpty) ...[
          Divider(height: 1, indent: _Entry.side, endIndent: _Entry.side, color: theme.colorScheme.outlineVariant.withValues(alpha: 0.55)),
          Padding(
            padding: const EdgeInsets.fromLTRB(_Entry.side, 10, _Entry.side, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (added.isNotEmpty) _changeLine(context, context.tr('Added today'), added, colors.todayBar),
              // These say themselves that they're left out ("No Tachanun at Mincha").
              if (omitted.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Text(omitted.join(' · '), style: theme.textTheme.bodyMedium?.copyWith(color: quiet)),
                ),
            ]),
          ),
        ],
      ]),
    );
  }

  Widget _changeLine(BuildContext context, String label, List<String> items, Color color) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Text.rich(
        TextSpan(children: [
          TextSpan(text: '$label  ', style: theme.textTheme.labelMedium?.copyWith(color: color, fontWeight: FontWeight.w700)),
          TextSpan(text: items.join(' · '), style: theme.textTheme.bodyMedium),
        ]),
      ),
    );
  }
}

/// A service, in the largest type on the page: opens it in the reader (with
/// its jump bar).
class _ServiceLine extends ConsumerWidget {
  final String sectionKey;
  final String en;
  final String he;
  final int date;

  /// The service for this time of day.
  final bool now;
  const _ServiceLine({required this.sectionKey, required this.en, required this.he, required this.date, required this.now});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final found = ref.watch(sectionRefProvider((sectionKey, date))).value;
    final fg = now ? theme.colorScheme.onPrimary : theme.colorScheme.onSurface;
    return Semantics(
      selected: now,
      child: Material(
        color: now ? theme.colorScheme.primary : theme.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: found == null ? null : () => context.push(readerPath(found.book, found.id)),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
            child: PrayerTitleText(
              en,
              he,
              fitWords: true,
              crossAxisAlignment: CrossAxisAlignment.center,
              enStyle: theme.textTheme.titleLarge?.copyWith(color: fg, fontWeight: FontWeight.w600),
              heStyle: theme.textTheme.headlineMedium?.copyWith(color: fg, fontWeight: FontWeight.w700, height: 1.3, letterSpacing: 0),
            ),
          ),
        ),
      ),
    );
  }
}

/// One of the day's other prayers, from another siddur when this one lacks
/// it (Shabbat in a weekday siddur).
class _SectionEntry extends ConsumerWidget {
  final String sectionKey;
  final String en;
  final String he;
  final int date;
  final bool rule;
  const _SectionEntry({required this.sectionKey, required this.en, required this.he, required this.date, required this.rule});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final found = ref.watch(sectionRefProvider((sectionKey, date))).value;
    if (found == null) return const SizedBox.shrink();
    return _Entry(en: en, he: he, today: true, rule: rule, onTap: () => context.push(readerPath(found.book, found.id)));
  }
}

/// Short prayers for through the day, each opening straight in the reader,
/// under the part of the day they belong to.
class _Contents extends StatelessWidget {
  const _Contents();

  static const _groups = [
    ('Morning', ['modehAni', 'netilat', 'asherYatzar', 'torahBlessings', 'tallit', 'tefillin']),
    ('Blessings', ['birkat', 'brachot', 'meeinShalosh', 'derech', 'refuah', 'blessChildren']),
    ('Closing & night', ['bedtime', 'aleinu', 'adonOlam', 'yigdal']),
  ];

  @override
  Widget build(BuildContext context) => _Sheet(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: LayoutBuilder(builder: (context, c) {
            Widget group((String, List<String>) g) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _GroupName(g.$1),
                  for (final (i, key) in g.$2.indexed) _PrayerEntry(prayerKey: key, rule: i > 0),
                ]);
            // The parts of the day in columns on a wide screen.
            if (c.maxWidth < 840) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final g in _groups) group(g)]);
            return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final g in _groups) Expanded(child: group(g))]);
          }),
        ),
      );
}

class _PrayerEntry extends ConsumerWidget {
  final String prayerKey;
  final bool rule;
  const _PrayerEntry({required this.prayerKey, required this.rule});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Me'ein Shalosh has a screen of its own; the rest are found in the
    // reader's siddurim.
    if (prayerKey == 'meeinShalosh') {
      return _Entry(en: "Me'ein Shalosh", he: 'מעין שלוש', rule: rule, onTap: () => context.push('/meein-shalosh'));
    }
    final item = catalogItem(prayerKey)!;
    final ref0 = ref.watch(prayerRefProvider(prayerKey));
    final found = ref0.value;
    // In no siddur. While it's looked up its line is already there, so the
    // page doesn't move under a finger.
    if (found == null && !ref0.isLoading) return const SizedBox.shrink();
    return _Entry(en: item.en, he: item.he, rule: rule, onTap: found == null ? null : () => context.push(readerPath(found.book, found.id)));
  }
}

/// The siddurim: Holidays & Seasons, each nusach (the star is the one
/// davened from), then Shabbat siddurim, found only after the others (see
/// [bookSearchOrder]), and the English commentary.
class _Books extends ConsumerWidget {
  final List<BookInfo> books;
  final String? defaultBook;
  const _Books({required this.books, required this.defaultBook});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    List<BookInfo> of(BookKind kind) => [for (final b in books) if (bookKind(b.title) == kind) b];
    return _Sheet(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _GroupName('Siddurim'),
          const _SeasonsEntry(),
          for (final b in [...of(BookKind.nusach), ...of(BookKind.shabbat)]) _BookEntry(book: b, isDefault: b.title == defaultBook),
          for (final b in of(BookKind.commentary))
            _Entry(
              en: b.title,
              he: b.heTitle,
              note: Text(context.tr('Commentary · opens in English'),
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              onTap: () => context.push('/siddur/book/${Uri.encodeComponent(b.title)}'),
            ),
        ]),
      ),
    );
  }
}

class _BookEntry extends ConsumerWidget {
  final BookInfo book;
  final bool isDefault;
  const _BookEntry({required this.book, required this.isDefault});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return _Entry(
      en: book.title,
      he: book.heTitle,
      onTap: () => context.push('/siddur/book/${Uri.encodeComponent(book.title)}'),
      trailing: NativeIconButton(
        tooltip: context.tr(isDefault ? 'Default' : 'Make default'),
        isSelected: isDefault,
        icon: Icon(isDefault ? Icons.star : Icons.star_outline, color: isDefault ? scheme.primary : scheme.outline),
        onPressed: () {
          if (!isDefault) ref.read(settingsProvider.notifier).update((s) => s.copyWith(defaultBook: () => book.title));
        },
      ),
    );
  }
}

/// Table of contents with today's applicability marks.
class BookScreen extends ConsumerWidget {
  final String book;
  const BookScreen({super.key, required this.book});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final root = ref.watch(bookIndexProvider(book));
    final resolver = ref.watch(resolverProvider(book));
    final date = ref.watch(readerDaytimeDateProvider);
    return Scaffold(
      appBar: GlassAppBar(
        title: Text(context.prayerTitle(ref.watch(settingsProvider), book, ref.watch(bookProvider(book)).value?.heTitle ?? book)),
        actions: [
          NativeIconButton(
            tooltip: context.tr('Text versions'),
            icon: const Icon(Icons.layers_outlined),
            onPressed: () => context.push('/siddur/book/${Uri.encodeComponent(book)}/versions'),
          ),
        ],
      ),
      body: root.when(
        loading: adaptiveProgress,
        error: (e, _) => Center(child: Text('$e')),
        data: (r) => ListView(children: [
          for (final c in r.children) _TocNode(book: book, node: c, resolver: resolver.value, date: date),
        ]),
      ),
    );
  }
}

class _TocNode extends ConsumerWidget {
  final String book;
  final SchemaNode node;
  final SiddurResolver? resolver;
  final HDate date;
  const _TocNode({required this.book, required this.node, required this.resolver, required this.date});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = SiddurColors.of(context);
    var ap = Applicability.always;
    String? label;
    final r = resolver;
    if (r != null) {
      // A section without a rule of its own goes by its parts (Selichot).
      final st = sectionStatus(r, node, (svc) => ref.watch(dayContextProvider((date.abs(), svc))));
      ap = st.ap == Applicability.unknown ? Applicability.always : st.ap;
      if (ap != Applicability.always && (st.labelEn != null || st.labelHe != null)) {
        label = conditionLabel(context, ref.watch(settingsProvider), st.labelEn, st.labelHe);
      }
    }
    final titleStyle = ap == Applicability.notToday ? TextStyle(color: colors.excluded) : null;
    final subtitle = switch (ap) {
      Applicability.today => Text(label == null ? context.tr('Today') : '${context.tr('Today')} · $label',
          style: theme.textTheme.bodySmall?.copyWith(color: colors.todayBar)),
      Applicability.notToday => Text(label == null ? context.tr('Not said today') : context.tr('Not today · {label}', {'label': label}),
          style: theme.textTheme.bodySmall?.copyWith(color: colors.excluded)),
      _ => null,
    };
    final read = NativeIconButton(
      tooltip: context.tr('Read'),
      icon: const Icon(Icons.chrome_reader_mode_outlined),
      onPressed: () => context.push(readerPath(book, node.id)),
    );
    final title = PrayerTitleText(node.en, node.he, enStyle: titleStyle, heStyle: TextStyle(fontSize: 17, color: titleStyle?.color));
    if (readsAsOne(node)) {
      return ListTile(
        title: title,
        subtitle: subtitle,
        onTap: () => context.push(readerPath(book, node.id)),
      );
    }
    return ExpansionTile(
      title: title,
      subtitle: subtitle,
      leading: read,
      childrenPadding: const EdgeInsets.only(left: 16),
      children: [for (final c in node.children) _TocNode(book: book, node: c, resolver: resolver, date: date)],
    );
  }
}

/// Whether a section opens as a single continuous text rather than a list
/// of its parts: leaves, and sections whose parts are at most one level
/// deep (e.g. the Amidah with its blessings, including nested ones such as
/// Modim / Al Hanisim).
bool readsAsOne(SchemaNode node) => node.children.every((c) => c.children.every((g) => g.isLeaf));

/// The Holidays & Seasons siddur, with what from it is said today.
class _SeasonsEntry extends ConsumerWidget {
  const _SeasonsEntry();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final hd = ref.watch(readerDaytimeDateProvider);
    final day = ref.watch(dayContextProvider((hd.abs(), Service.shacharit)));
    final night = ref.watch(dayContextProvider((hd.abs(), Service.maariv)));
    final theme = Theme.of(context);
    final now = [
      for (final g in catalogGroups)
        for (final i in g.items)
          if (itemTime(i, day, night) != ItemTime.none) i,
    ];
    return _Entry(
      en: 'Holidays & Seasons',
      he: 'מועדים וזמנים',
      rule: false,
      onTap: () => context.push('/siddur/seasons'),
      note: now.isEmpty
          ? Text(context.tr('Hoshanot, Lulav, Selichot, Chanukah candles and more'),
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant))
          : Text('${context.tr('Today')}: ${now.map((i) => context.prayerTitle(s, i.en, i.he)).join(', ')}',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.tertiary)),
    );
  }
}
