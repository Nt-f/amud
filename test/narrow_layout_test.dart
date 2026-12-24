import 'dart:io';

import 'package:amud/core/adaptive.dart';
import 'package:amud/core/format.dart';
import 'package:amud/core/l10n.dart';
import 'package:amud/core/providers.dart';
import 'package:amud/core/search.dart';
import 'package:amud/core/settings.dart';
import 'package:amud/core/split_row.dart';
import 'package:amud/core/storage.dart';
import 'package:amud/core/theme.dart';
import 'package:amud/features/home/card_registry.dart';
import 'package:amud/features/home/cards/builtin_cards.dart';
import 'package:amud/features/home/cards/day_sky_card.dart';
import 'package:amud/features/home/home_screen.dart';
import 'package:amud/features/integrations/seasonal_windows.dart';
import 'package:amud/features/personal_dates/personal_dates_screen.dart';
import 'package:amud/features/siddur/book_kind.dart';
import 'package:amud/features/siddur/leining_block.dart';
import 'package:amud/features/siddur/library_screen.dart';
import 'package:amud/features/siddur/meein_shalosh_screen.dart';
import 'package:amud/features/siddur/reader_choices.dart';
import 'package:amud/features/siddur/reader_screen.dart';
import 'package:amud/features/torah/shnayim_mikra.dart';
import 'package:amud/features/torah/torah_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:amud/features/zmanim/zmanim_screen.dart';
import 'package:amud/core/glass.dart';
import 'package:amud/core/focus_mode.dart';
import 'package:amud/features/integrations/hachama_reader.dart';
import 'package:amud/features/settings/settings_screen.dart' show PaletteChip;
import 'package:hebcal/hebcal.dart';
import 'package:timezone/timezone.dart' as tz;

/// The reader's app bar on a phone [width] wide at text size [scale]: four
/// tools, the link going into the menu first, then Why today?, then the date.
/// With the [compass] first, text settings can go too.
Future<void> _bar(WidgetTester t, double width, double scale, {bool compass = false}) async {
  t.view.physicalSize = Size(width, 800);
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  await t.pumpWidget(MaterialApp(
    home: Builder(
      builder: (context) => Scaffold(
        appBar: AppBar(
          leading: const BackButton(),
          title: const Text('Shacharis'),
          actions: fitBarActions(context, 'Shacharis', spare: compass ? const [2, 1, 3, 4] : const [1, 0, 2], [
            if (compass) const BarTool.custom(SizedBox(key: Key('compass'), width: 48, height: 48)),
            for (final i in [Icons.help_outline, Icons.link, Icons.event, Icons.text_fields])
              BarTool(tooltip: '${i.codePoint}', icon: Icon(i), onPressed: () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('tapped ${i.codePoint}')))),
          ]),
        ),
      ),
    ),
  ));
}

final _menu = find.byType(PopupMenuButton<VoidCallback>);

/// [child] on a phone [width] wide (and [height] tall) at text size
/// [scale], at [now] in New York, with its own storage.
Future<ProviderContainer> _phone(WidgetTester t, double width, double scale, DateTime now, Widget child, {double height = 900}) async {
  t.view.physicalSize = Size(width, height);
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  late Storage storage;
  await t.runAsync(() async {
    final dir = await Directory.systemTemp.createTemp('narrow');
    addTearDown(() => dir.delete(recursive: true));
    storage = await Storage.openAt(dir.path, name: 'narrow');
  });
  final registry = CardRegistry();
  registerBuiltInCards(registry);
  registerSeasonalCards(registry);
  final c = ProviderContainer(overrides: [
    storageProvider.overrideWithValue(storage),
    nowProvider.overrideWith((ref) => Stream.value(now)),
    cardRegistryProvider.overrideWithValue(registry),
  ]);
  addTearDown(c.dispose);
  await t.pumpWidget(UncontrolledProviderScope(
    container: c,
    child: MaterialApp(
      theme: buildTheme(const AppSettings(), Brightness.light),
      builder: (context, w) => AppText(lang: UiLanguage.en, ashkenazi: true, child: w!),
      home: child,
    ),
  ));
  await t.pump();
  return c;
}

/// A dashboard card of [type], [span] columns of a two-column phone.
Widget _card(String type, {int span = 2, Map<String, Object?> settings = const {}}) {
  final r = CardRegistry();
  registerBuiltInCards(r);
  registerSeasonalCards(r);
  return Scaffold(
    body: LayoutBuilder(builder: (context, c) {
      final w = span == 2 ? c.maxWidth - 24 : (c.maxWidth - 36) / 2;
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: w,
            child: Consumer(builder: (context, ref, _) {
              final t = r[type]!;
              return t.build(context, ref, CardConfig(id: 'x', type: type, span: span, settings: {...t.defaults, ...settings}));
            }),
          ),
        ),
      );
    }),
  );
}

/// Whether [text] is set whole: no line cut short with an ellipsis.
bool _whole(WidgetTester t, String text) => !t.renderObject<RenderParagraph>(find.text(text)).didExceedMaxLines;

/// Whether no word of [text] breaks mid-word: it's set at least as wide as
/// its longest word.
bool _unbroken(WidgetTester t, String text) {
  final p = t.renderObject<RenderParagraph>(find.text(text));
  return p.size.width >= p.getMinIntrinsicWidth(double.infinity);
}

/// Me'ein Shalosh's text: how much it's scaled down, where it's shown, the
/// card it's in, and the page's scroll position.
({double scale, Rect text, Rect card, ScrollPosition scroll}) _bracha(WidgetTester t) {
  final card = find.byType(Card);
  final text = find.descendant(of: card, matching: find.byType(Directionality)).first;
  final rect = t.getRect(text);
  return (scale: rect.width / t.renderObject<RenderBox>(text).size.width, text: rect, card: t.getRect(card), scroll: Scrollable.of(t.element(text)).position);
}

DateTime _ny(int y, int m, int d, int h) => tz.TZDateTime(tz.getLocation('America/New_York'), y, m, d, h);

void main() {
  setUpAll(initHebcal);

  testWidgets('every tool on the bar where the title has room', (t) async {
    await _bar(t, 412, 1);
    expect(_menu, findsNothing);
    for (final i in [Icons.help_outline, Icons.link, Icons.event, Icons.text_fields]) {
      expect(find.byIcon(i), findsOneWidget);
    }
  });

  testWidgets('on a 360dp Samsung the link and Why today? go in a menu', (t) async {
    await _bar(t, 360, 1);
    expect(_menu, findsOneWidget);
    expect(find.byIcon(Icons.link), findsNothing);
    expect(find.byIcon(Icons.help_outline), findsNothing);
    expect(find.byIcon(Icons.event), findsOneWidget);
    expect(find.byIcon(Icons.text_fields), findsOneWidget);

    // Still there, and still work, from the menu.
    await t.tap(_menu);
    await t.pumpAndSettle();
    expect(find.byIcon(Icons.link), findsOneWidget);
    await t.tap(find.byIcon(Icons.link));
    await t.pumpAndSettle();
    expect(find.text('tapped ${Icons.link.codePoint}'), findsOneWidget);
  });

  testWidgets('narrower still, with large text, only text settings stay', (t) async {
    await _bar(t, 320, 1.3);
    expect(_menu, findsOneWidget);
    expect(find.byIcon(Icons.event), findsNothing);
    expect(find.byIcon(Icons.text_fields), findsOneWidget);
  });

  testWidgets('the compass to the Western Wall takes no room from the title; at 320dp text settings goes in the menu', (t) async {
    double title() => t.getSize(find.text('Shacharis')).width;
    for (final (width, scale) in [(360.0, 1.0), (320.0, 1.3)]) {
      await _bar(t, width, scale);
      final without = title();
      await _bar(t, width, scale, compass: true);
      expect(find.byKey(const Key('compass')), findsOneWidget);
      expect(title(), without);
    }
    expect(find.byIcon(Icons.text_fields), findsNothing);
    await _bar(t, 360, 1, compass: true);
    expect(find.byIcon(Icons.text_fields), findsOneWidget);
  });

  for (final (width, scale) in const [(360.0, 1.3), (320.0, 1.3)]) {
    testWidgets('the Torah reading at ${width}dp, $scale× text: open, each aliyah one justified paragraph', (t) async {
      t.view.physicalSize = Size(width, 1600);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      MikraVerse v(int c, int n) => (at: (chapter: c, verse: n), he: 'וַיְהִי עֶרֶב וַיְהִי בֹקֶר פָּסוּק $n', targum: '', en: 'In the beginning, verse $n.', para: '');
      await t.pumpWidget(ProviderScope(
        overrides: [
          readerSettingsProvider.overrideWithValue(const AppSettings(layout: TextLayout.sideBySide)),
          chumashBookProvider.overrideWith((ref, book) async => (name: 'Genesis', enCredit: '', verses: [for (var n = 1; n <= 6; n++) v(1, n)])),
        ],
        child: MaterialApp(
          theme: buildTheme(const AppSettings(), Brightness.light),
          builder: (context, w) => AppText(lang: UiLanguage.en, ashkenazi: true, child: w!),
          home: const Scaffold(
            body: SingleChildScrollView(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: LeiningBlock({
                  'parsha': ['Bereshit'],
                  'book': 1,
                  'scope': 'shabbat',
                  'ranges': [[1, 1, 1, 3], [1, 4, 1, 6]],
                }),
              ),
            ),
          ),
        ),
      ));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      // Open without a tap, each aliyah under its name.
      expect(find.textContaining('כהן'), findsOneWidget);
      expect(find.textContaining('לוי'), findsOneWidget);
      // Each aliyah's verses are one justified paragraph.
      final hebrew = find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText().contains('פָּסוּק'));
      expect(hebrew, findsNWidgets(2));
      for (final e in hebrew.evaluate()) {
        final r = e.widget as RichText;
        expect(r.textAlign, TextAlign.justify);
      }
      final first = (hebrew.evaluate().first.widget as RichText).text.toPlainText();
      expect(first, allOf(contains('פָּסוּק 1'), contains('פָּסוּק 3')));
      expect(first, isNot(contains('פָּסוּק 4')));
    });
  }

  test('a time never leaves AM or PM on a line of its own', () {
    final loc = SavedLocation.newYork.toLocation();
    expect(formatTime(tz.TZDateTime(loc.tzLocation, 2026, 10, 19, 15, 22), loc, hour12: true), '3:22 PM');
  });

  testWidgets('in a Hebrew interface a time reads "3:22 PM", not "PM 3:22"', (t) async {
    final loc = SavedLocation.newYork.toLocation();
    dateLocale = 'he';
    addTearDown(() => dateLocale = 'en');
    final text = 'היום: ${formatTime(tz.TZDateTime(loc.tzLocation, 2026, 10, 19, 15, 22), loc, hour12: true)}';
    final p = TextPainter(text: TextSpan(text: text), textDirection: TextDirection.rtl)..layout();
    addTearDown(p.dispose);
    double left(String s) {
      final i = text.indexOf(s);
      return p.getBoxesForSelection(TextSelection(baseOffset: i, extentOffset: i + 1)).first.left;
    }

    expect(left('3'), lessThan(left('P')));
    // And the Hebrew still comes first, on the right.
    expect(left('3'), lessThan(left('ה')));
  });

  test('a Hebrew date wraps whole', () {
    expect(keepTogether('ח׳ חשון תשפ״ז'), 'ח׳ חשון תשפ״ז');
  });

  for (final (width, scale) in [(360.0, 1.3), (320.0, 1.3)]) {
    testWidgets('zmanim at ${width}dp, $scale× text: a line through the day, now on it, and the year’s shkiah', (t) async {
      await _phone(t, width, scale, _ny(2026, 12, 18, 10), const ZmanimScreen(), height: 4000);
      expect(t.takeException(), isNull);
      expect(find.textContaining('Now · '), findsOneWidget);
      // Now sits after the times passed and before the next.
      final now = t.getRect(find.textContaining('Now · ')).top;
      expect(t.getRect(find.text('Sunrise (Netz)')).top, lessThan(now));
      expect(t.getRect(find.text('Midday (Chatzos)')).top, greaterThan(now));
      await t.scrollUntilVisible(find.text('Shkiah through the year'), 300,
          scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first);
      expect(t.takeException(), isNull);
      expect(find.textContaining(RegExp(r'^Earliest \d')), findsOneWidget);
      expect(find.text('Tishrei'), findsOneWidget);
      expect(find.text('Teves'), findsOneWidget);
    });
  }

  testWidgets('a special time stands at the card’s edge, beside its name or under it', (t) async {
    await _phone(t, 320, 1.3, _ny(2026, 12, 24, 10), const ZmanimScreen(), height: 4000);
    expect(t.takeException(), isNull);
    final card = find.ancestor(of: find.text('Today\'s special times'), matching: find.byType(Card));
    final time = find.descendant(of: card, matching: find.textContaining(RegExp(r'\d:\d\d')));
    expect(t.getRect(time.last).right, moreOrLessEquals(t.getRect(find.descendant(of: card, matching: find.byType(SplitRow)).last).right, epsilon: 1));
  });

  testWidgets('the title of the personal dates isn’t cut', (t) async {
    await _phone(t, 320, 1.3, _ny(2026, 12, 24, 10), const PersonalDatesScreen());
    expect(t.takeException(), isNull);
    final title = find.text('Personal Hebrew dates');
    expect(t.getRect(title).right, lessThanOrEqualTo(320));
    expect(t.renderObject<RenderParagraph>(find.descendant(of: title, matching: find.byType(RichText))).didExceedMaxLines, isFalse);
  });

  testWidgets('on iOS 26 a page scrolls under its glass bar, starting below it, its buttons on one capsule', (t) async {
    debugLiquidGlass = true;
    addTearDown(() => debugLiquidGlass = null);
    await _phone(t, 360, 1.3, _ny(2026, 12, 18, 10), const ZmanimScreen(), height: 1200);
    expect(t.takeException(), isNull);
    final bar = t.getRect(find.byWidgetPredicate((w) => w is AppBar));
    final scaffold = t.widget<Scaffold>(find.byType(Scaffold).first);
    expect(scaffold.extendBodyBehindAppBar, isTrue);
    expect(find.byType(GlassBackdrop), findsOneWidget);
    expect(find.descendant(of: find.byType(GlassCapsule), matching: find.byType(IconButton)), findsNWidgets(2));
    // The list runs from the top of the screen, under the bar; its first
    // line starts below the bar.
    expect(t.getRect(find.byType(ListView).first).top, 0);
    expect(t.getRect(find.byType(ChoiceBar<Object>)).top, greaterThan(bar.bottom));
  });

  testWidgets('on iOS 26 a page with no glass bar of its own (the reader) gets no gap above it', (t) async {
    debugLiquidGlass = true;
    addTearDown(() => debugLiquidGlass = null);
    late EdgeInsets inside, above;
    await t.pumpWidget(MediaQuery(
      data: const MediaQueryData(padding: EdgeInsets.only(top: 47, bottom: 34)),
      child: MaterialApp(home: Builder(builder: (context) {
        above = pagePadding(context, const EdgeInsets.only(top: 8));
        return Scaffold(body: Builder(builder: (context) {
          inside = pagePadding(context, const EdgeInsets.only(top: 8));
          return const SizedBox();
        }));
      })),
    ));
    expect(above.top, 8);
    expect(inside.top, 8);
    expect(inside.bottom, 34);
  });

  group('on iOS 26 a reader\'s bars float over its text on one sheet of glass', () {
    setUp(() => debugLiquidGlass = true);
    tearDown(() => debugLiquidGlass = null);

    Rect bars(WidgetTester t) => t.getRect(find.byType(GlassBars));

    testWidgets('Birkat HaChama: the text starts below them, and focus mode hides them', (t) async {
      final c = await _phone(t, 360, 1.3, _ny(2026, 12, 18, 10), const HachamaReader());
      await t.pump();
      expect(t.takeException(), isNull);
      expect(find.descendant(of: find.byType(ReaderFrame), matching: find.byType(GlassBackdrop)), findsNWidgets(2));
      expect(t.getRect(find.byType(ListView)).top, 0);
      final first = find.descendant(of: find.byType(ListView), matching: find.byType(Text)).first;
      expect(t.getRect(first).top, greaterThanOrEqualTo(bars(t).bottom));
      final before = t.getRect(first).top;
      c.read(focusModeProvider.notifier).state = true;
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      // The bars slide away, and the text takes their room.
      final barsRoom = before - t.getRect(first).top;
      expect(barsRoom, greaterThan(40));
      expect(t.getRect(first).top, lessThan(40));
      expect(t.getRect(find.byType(GlassBars)).bottom, lessThanOrEqualTo(0));
      c.read(focusModeProvider.notifier).state = false;
      await t.pumpAndSettle();
      expect(t.getRect(first).top, before);
    });

    testWidgets('further on, the line being read stays where it is as the bars go and come back', (t) async {
      final c = await _phone(t, 360, 1.3, _ny(2026, 12, 18, 10), const HachamaReader(), height: 480);
      await t.drag(find.byType(ListView), const Offset(0, -500));
      await t.pumpAndSettle();
      final lines = find.descendant(of: find.byType(ListView), matching: find.byType(Text));
      final line = lines.evaluate().map((e) => e.widget).firstWhere((w) => t.getRect(find.byWidget(w)).top > 200) as Text;
      expect(t.state<ScrollableState>(find.byType(Scrollable).first).position.pixels, greaterThan(100));
      final at = t.getRect(find.text(line.data!)).top;
      c.read(focusModeProvider.notifier).state = true;
      await t.pump();
      await t.pump(const Duration(milliseconds: 80));
      expect(t.getRect(find.text(line.data!)).top, moreOrLessEquals(at, epsilon: 0.5));
      await t.pumpAndSettle();
      expect(t.getRect(find.text(line.data!)).top, moreOrLessEquals(at, epsilon: 0.5));
      c.read(focusModeProvider.notifier).state = false;
      await t.pumpAndSettle();
      expect(t.getRect(find.text(line.data!)).top, moreOrLessEquals(at, epsilon: 0.5));
      expect(t.takeException(), isNull);
    });

    testWidgets("Me'ein Shalosh: the bar stays, glass over the text", (t) async {
      await _phone(t, 360, 1.3, _ny(2026, 11, 3, 12), const MeeinShaloshScreen(), height: 780);
      expect(t.takeException(), isNull);
      expect(find.byType(GlassBackdrop), findsOneWidget);
      final bar = t.widget<SliverAppBar>(find.byType(SliverAppBar));
      expect(bar.pinned, isTrue);
      expect(bar.floating, isFalse);
    });
  });

  // Home opens on the sky: the date whole on it, the day's line under it.
  for (final (width, scale) in [(360.0, 1.0), (360.0, 1.3), (320.0, 1.3)]) {
    testWidgets('Home at ${width}dp, $scale× text: the Hebrew date on the sky, which scrolls away under the search bar', (t) async {
      await _phone(t, width, scale, _ny(2027, 1, 12, 9), const HomeScreen());
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      final card = find.byType(DaySkyCard);
      expect(card, findsOneWidget);
      final page = Offset.zero & Size(width, 900);
      final date = t.getRect(find.text('ד׳ שְׁבָט תשפ״ז'));
      expect(page.contains(date.topLeft) && page.contains(date.bottomRight - const Offset(1, 1)), isTrue, reason: '$date');
      // Below the search bar, not behind it.
      expect(date.top, greaterThan(t.getRect(find.byType(SearchBar)).bottom));
      expect(find.textContaining('Netz'), findsWidgets);
      expect(find.textContaining('Shkiah'), findsWidgets);
      bool onSky() => t.widget<PageSearchBar>(find.byType(PageSearchBar)).onSky;
      expect(onSky(), isTrue);
      await t.drag(find.byType(SingleChildScrollView).last, const Offset(0, -1200), warnIfMissed: false);
      await t.pumpAndSettle();
      expect(onSky(), isFalse);
      expect(t.takeException(), isNull);
    });
  }

  for (final (width, scale) in [(360.0, 1.3), (320.0, 1.3)]) {
    testWidgets('Next up at ${width}dp, $scale× text: the service whole, its buttons on the card', (t) async {
      await _phone(t, width, scale, _ny(2026, 12, 17, 8), _card('nextUp'));
      expect(t.takeException(), isNull);
      // The other two services under it, each with its time.
      expect(find.text('Minchah'), findsOneWidget);
      expect(find.textContaining(RegExp(r'^From \d')), findsOneWidget);
      expect(find.text('Maariv'), findsOneWidget);
      expect(find.textContaining(RegExp(r'^Tzeis \d')), findsOneWidget);
      final card = t.getRect(find.byType(Card));
      for (final b in t.widgetList(find.byWidgetPredicate((w) => w is ButtonStyleButton))) {
        final r = t.getRect(find.byWidget(b));
        expect(r.right, lessThanOrEqualTo(card.right));
        expect(r.bottom, lessThanOrEqualTo(card.bottom));
      }
      expect(find.text('Shacharis'), findsOneWidget);
      expect(find.text('Open Shacharis'), findsOneWidget);
      for (final e in [...find.text('Shacharis').evaluate(), ...find.text('Open Shacharis').evaluate()]) {
        final p = e.renderObject! as RenderParagraph;
        expect(p.size.width, greaterThanOrEqualTo(p.getMinIntrinsicWidth(double.infinity)));
        expect(p.didExceedMaxLines, isFalse);
      }
    });

    testWidgets('the colour themes at ${width}dp, $scale× text: each name whole', (t) async {
      await _phone(t, width, scale, _ny(2026, 12, 17, 8), Scaffold(body: Consumer(builder: (context, ref, _) {
        final s = ref.watch(settingsProvider);
        return Wrap(spacing: 8, runSpacing: 8, children: [
          for (final p in AppPalette.values) PaletteChip(palette: p, settings: s, selected: p == s.palette, onTap: () {}),
        ]);
      })));
      expect(t.takeException(), isNull);
      for (final name in ['Amud', 'Techeles', 'Jerusalem stone', 'Olive', 'Custom']) {
        expect(_whole(t, name), isTrue, reason: name);
        expect(_unbroken(t, name), isTrue, reason: name);
        expect(t.getRect(find.text(name)).right, lessThanOrEqualTo(width));
      }
    });
  }

  group('Kiddush Levana', () {
    testWidgets('the card’s name is whole, with no status badge beside it', (t) async {
      // Thursday before Tammuz 5787's window, which opens Motzei Shabbos.
      // (The test font's letters are about twice as wide as Roboto's, so
      // 360dp here is tighter than 320dp with 1.3× text on a phone.)
      await _phone(t, 360, 1, _ny(2027, 7, 8, 12), _card('levanaWindow'));
      // The color and "Opens …" say it's not open yet.
      expect(find.text('Not open yet'), findsNothing);
      expect(_whole(t, 'Kiddush Levanah window'), isTrue);
      await _phone(t, 412, 1, _ny(2027, 7, 8, 12), _card('levanaWindow'));
      expect(_whole(t, 'Kiddush Levanah window'), isTrue);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 20));
    });

  });

  for (final (width, scale) in [(360.0, 1.3), (320.0, 1.3)]) {
    testWidgets('the Torah tab at ${width}dp, $scale× text: Chumash, Tehillim, the sefarim with the day\'s learning, and the measures', (t) async {
      await _phone(t, width, scale, _ny(2026, 12, 17, 8), const TorahScreen(), height: 2800);
      expect(t.takeException(), isNull);
      for (final name in ['Shnayim Mikra', 'Tehillim', 'OpenScroll', 'Gemara', 'Mishnah', 'Kitzur Shulchan Aruch', 'Rambam', 'Mussar', 'Shiurim']) {
        expect(find.text(name), findsOneWidget, reason: name);
        expect(_whole(t, name), isTrue, reason: name);
        // The test font is twice as wide as a real one: too wide for the narrowest.
        if (width > 320) expect(_unbroken(t, name), isTrue, reason: name);
      }
      expect(find.textContaining(RegExp(r'^Today: Arachin \d+$')), findsOneWidget);
      expect(find.byIcon(Icons.today), findsNWidgets(5));
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 20));
    });
  }

  // The Siddur tab reads as a contents page: English one side, Hebrew the other.
  for (final (width, scale) in [(360.0, 1.0), (360.0, 1.3), (320.0, 1.3)]) {
    testWidgets('the Siddur tab at ${width}dp, $scale× text: every name whole, in English and Hebrew', (t) async {
      final c = await _phone(t, width, scale, _ny(2026, 12, 17, 8), const LibraryScreen(), height: 4000);
      // The siddurim are read from the bundle.
      final until = DateTime.now().add(const Duration(seconds: 60));
      while (find.text('שחרית').evaluate().isEmpty && DateTime.now().isBefore(until)) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await t.pump();
      }
      expect(t.takeException(), isNull);
      for (final name in ['Shacharis', 'שחרית', 'Minchah', 'Maariv', 'Modeh Ani', 'מודה אני', 'Tefillin', 'Mi Sheberach for the sick', 'Bedtime Shema', 'Holidays & Seasons', 'Siddur Edot HaMizrach']) {
        expect(find.text(name), findsOneWidget, reason: name);
        expect(_whole(t, name) && _unbroken(t, name), isTrue, reason: name);
        expect(t.getRect(find.text(name)).right, lessThanOrEqualTo(width - 16), reason: name);
      }
      // Hebrew names alone: the services still run the width of the page.
      c.read(settingsProvider.notifier).update((s) => s.copyWith(titleLanguage: TitleLanguage.hebrew));
      await t.pump();
      // The tests here share one open box: put the setting back for the next.
      addTearDown(() => c.read(settingsProvider.notifier).update((s) => s.copyWith(titleLanguage: TitleLanguage.auto)));
      expect(find.text('Modeh Ani'), findsNothing);
      for (final name in ['שחרית', 'מנחה', 'ערבית']) {
        expect(t.getSize(find.ancestor(of: find.text(name), matching: find.byType(InkWell)).first).width, width - 48, reason: name);
      }
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 20));
    });
  }

  testWidgets('a compact minyan card shrinks GoDaven rather than breaking it, the link beside it', (t) async {
    await _phone(t, 320, 1.3, _ny(2026, 10, 19, 12), _card('minyan', span: 1));
    expect(_unbroken(t, 'GoDaven'), isTrue);
    expect(_unbroken(t, 'Minyanim near New York'), isTrue);
    // Not on a line of its own under the card's name.
    final name = t.getRect(find.text('GoDaven'));
    expect(t.getCenter(find.byIcon(Icons.open_in_new)).dy, inInclusiveRange(name.top, name.bottom));

    // Where there's room, the link stays beside the card's name and GoDaven
    // keeps its size.
    await _phone(t, 412, 1, _ny(2026, 10, 19, 12), _card('minyan'));
    final heading = t.getRect(find.text('Find a minyan'));
    expect(t.getCenter(find.byIcon(Icons.open_in_new)).dy, inInclusiveRange(heading.top, heading.bottom));
    expect(t.getRect(find.text('GoDaven')).width, closeTo(t.getSize(find.text('GoDaven')).width, 0.01));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 20));
  });

  for (final (width, scale) in [(360.0, 1.3), (320.0, 1.3), (412.0, 1.0)]) {
    testWidgets('editing the dashboard at ${width}dp, $scale× text: each card with its controls, its settings with a preview', (t) async {
      t.view.physicalSize = Size(width, 900);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      late Storage storage;
      await t.runAsync(() async {
        final dir = await Directory.systemTemp.createTemp('narrow');
        addTearDown(() => dir.delete(recursive: true));
        // Its own box: Hive keeps one per name open between tests.
        storage = await Storage.openAt(dir.path, name: 'dashboard${width.toInt()}');
        await storage.writeJson('dashboardVersion', 5);
        await storage.writeJson('dashboard', [
          const CardConfig(id: 'a', type: 'levanaWindow', span: 2, settings: {'onlyWhenOpen': true}).toJson(),
          const CardConfig(id: 'b', type: 'hachamaWindow').toJson(),
          const CardConfig(id: 'c', type: 'nextZman').toJson(),
        ]);
      });
      final r = CardRegistry();
      registerBuiltInCards(r);
      registerSeasonalCards(r);
      final c = ProviderContainer(overrides: [
        storageProvider.overrideWithValue(storage),
        cardRegistryProvider.overrideWithValue(r),
        nowProvider.overrideWith((ref) => Stream.value(_ny(2027, 7, 1, 12))),
      ]);
      addTearDown(c.dispose);
      await t.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          theme: buildTheme(const AppSettings(), Brightness.light),
          builder: (context, w) => AppText(lang: UiLanguage.en, ashkenazi: true, child: w!),
          home: const HomeScreen(),
        ),
      ));
      await t.pump();
      // Kiddush Levana is closed, so hidden until editing.
      expect(find.text('Kiddush Levanah window'), findsNothing);
      await t.tap(find.text('Edit dashboard'));
      await t.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 5));
      expect(find.text('Kiddush Levanah window'), findsOneWidget);
      expect(find.byTooltip('Remove'), findsNWidgets(3));
      expect(t.takeException(), isNull);
      // Moving the second card first.
      await t.ensureVisible(find.byTooltip('Move earlier').at(1));
      await t.pump();
      await t.tap(find.byTooltip('Move earlier').at(1));
      await t.pump();
      expect([for (final x in c.read(dashboardProvider)) x.id], ['b', 'a', 'c']);
      // Its settings, with the card above them, follow the size chosen.
      // (The card itself takes no taps while editing: they open its settings.)
      await t.ensureVisible(find.text('Kiddush Levanah window'));
      await t.pump();
      await t.tap(find.text('Kiddush Levanah window'), warnIfMissed: false);
      await t.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 5));
      expect(find.text('Kiddush Levanah window'), findsNWidgets(2));
      final preview = find.ancestor(of: find.text('Kiddush Levanah window').last, matching: find.byType(Card));
      final wide = t.getSize(preview).width;
      await t.tap(find.text('Compact'));
      await t.pump();
      expect(t.takeException(), isNull);
      // One column at 1.3× text, where compact cards are full width too.
      expect(t.getSize(preview).width, scale > 1 ? wide : lessThan(wide));
      expect(t.getRect(find.text('Save')).bottom, lessThan(900));
      await t.tap(find.text('Save'));
      await t.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 5));
      expect(c.read(dashboardProvider).firstWhere((x) => x.id == 'a').span, 1);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 20));
    });
  }

  group("Me'ein Shalosh", () {
    testWidgets('on an ordinary phone the bracha still fits without scrolling', (t) async {
      await _phone(t, 360, 1.0, _ny(2026, 11, 3, 12), const MeeinShaloshScreen(), height: 780);
      await t.pumpAndSettle();
      expect(_bracha(t).scroll.maxScrollExtent, 0);
      await t.tap(find.text('Al HaMichya'));
      await t.pumpAndSettle();
      expect(_bracha(t).scroll.maxScrollExtent, 0);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 20));
    });

    for (final (w, h) in [(240.0, 320.0), (320.0, 240.0)]) {
      for (final scale in [1.0, 1.3]) {
        testWidgets('on a ${w.toInt()}×${h.toInt()} flip phone, $scale× text, it scrolls at the reader\'s text size, its end not cut off', (t) async {
          await _phone(t, w, scale, _ny(2026, 11, 3, 12), const MeeinShaloshScreen(), height: h);
          await t.pumpAndSettle();
          for (final pick in [null, 'Al HaMichya']) {
            if (pick != null) {
              await t.tap(find.text(pick));
              await t.pumpAndSettle();
            }
            var b = _bracha(t);
            expect(b.scale, closeTo(1, 0.001), reason: 'text scaled to ${b.scale}');
            expect(b.scroll.maxScrollExtent, greaterThan(0));
            b.scroll.jumpTo(b.scroll.maxScrollExtent);
            await t.pump();
            b = _bracha(t);
            // The whole bracha is inside its card, and the card's end is on
            // screen, with the title bar out of its way.
            expect(b.text.bottom, lessThanOrEqualTo(b.card.bottom));
            expect(b.card.bottom, lessThanOrEqualTo(h));
            expect(find.text("Me'ein Shalosh").hitTestable(), findsNothing);
            b.scroll.jumpTo(0);
            await t.pump();
          }
          await t.pumpWidget(const SizedBox());
          await t.pump(const Duration(seconds: 20));
        });
      }
    }

    testWidgets("a flip phone's keypad scrolls it down and back up", (t) async {
      await _phone(t, 240, 1.0, _ny(2026, 11, 3, 12), const MeeinShaloshScreen(), height: 320);
      await t.pumpAndSettle();
      final scroll = _bracha(t).scroll;
      await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await t.pumpAndSettle();
      final down = scroll.pixels;
      expect(down, greaterThan(0));
      await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await t.pumpAndSettle();
      expect(scroll.pixels, greaterThan(down));
      await t.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await t.pumpAndSettle();
      expect(scroll.pixels, 0);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 20));
    });
  });

  for (final width in [320.0, 360.0]) {
    for (final lang in UiLanguage.values) {
      testWidgets('the Selichot custom at ${width}dp, 1.3× text, ${lang.name}: a whole dropdown, and picking from it', (t) async {
        t.view.physicalSize = Size(width, 700);
        t.view.devicePixelRatio = 1;
        t.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(t.view.reset);
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        String? picked;
        await t.pumpWidget(MaterialApp(
          theme: buildTheme(const AppSettings(), Brightness.light),
          builder: (context, w) => AppText(lang: lang, ashkenazi: true, child: w!),
          home: Scaffold(body: ChoiceRow(choice: readerChoices['selichot']!, picked: 'polin', onPick: (k) => picked = k)),
        ));
        expect(t.takeException(), isNull);
        final menu = t.getRect(find.byType(DropdownMenu<String>));
        expect(menu.left, greaterThanOrEqualTo(0));
        expect(menu.right, lessThanOrEqualTo(width));
        await t.tap(find.byType(DropdownMenu<String>));
        await t.pumpAndSettle();
        final lita = switch (lang) { UiLanguage.en => 'Minhag Lita', UiLanguage.he => 'מנהג ליטא', UiLanguage.yi => 'מנהג ליטע' };
        await t.tap(find.text(lita).last);
        await t.pumpAndSettle();
        expect(picked, 'lita');
        expect(t.takeException(), isNull);
      });
    }
  }

  for (final width in [320.0, 360.0]) {
    for (final lang in UiLanguage.values) {
      testWidgets("the jump bar's three choices at ${width}dp, 1.3× text, ${lang.name}: each name whole", (t) async {
        t.view.physicalSize = Size(width, 700);
        t.view.devicePixelRatio = 1;
        t.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(t.view.reset);
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        await t.pumpWidget(MaterialApp(
          theme: buildTheme(const AppSettings(), Brightness.light),
          builder: (context, w) => AppText(lang: lang, ashkenazi: true, child: w!),
          home: Scaffold(
            body: Padding(
              // The reader settings sheet's margins.
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Builder(
                builder: (context) => ChoiceBar<JumpDetail>(
                  options: [
                    (JumpDetail.keyPoints, context.tr('Key points'), null),
                    (JumpDetail.parts, context.tr('Main sections'), null),
                    (JumpDetail.sections, context.tr('Every section'), null),
                  ],
                  selected: JumpDetail.parts,
                  onChanged: (_) {},
                ),
              ),
            ),
          ),
        ));
        expect(t.takeException(), isNull);
        for (final label in ['Key points', 'Main sections', 'Every section']) {
          final text = find.text(AppText(lang: lang, ashkenazi: true, child: const SizedBox()).tr(label));
          expect(text, findsOneWidget, reason: label);
          final p = t.renderObject<RenderParagraph>(text);
          expect(p.didExceedMaxLines, isFalse, reason: label);
          expect(p.size.width, greaterThanOrEqualTo(p.getMaxIntrinsicWidth(double.infinity) - 0.5), reason: '$label is cut');
          final r = t.getRect(text);
          expect(r.left, greaterThanOrEqualTo(0));
          expect(r.right, lessThanOrEqualTo(width));
        }
      });
    }
  }

  testWidgets('a large title with a line under it stays inside its bar at 1.3×', (t) async {
    t.view.physicalSize = const Size(320, 700);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    await t.pumpWidget(MaterialApp(
      theme: buildTheme(const AppSettings(), Brightness.light),
      home: Scaffold(
        appBar: GlassAppBar(large: true, title: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Zmanim'), Text('New York')])),
      ),
    ));
    expect(t.getRect(find.text('Zmanim')).top, greaterThanOrEqualTo(4));
    expect(t.getRect(find.text('New York')).bottom, lessThanOrEqualTo(60));
  });

  // On an iPhone 18 Pro's 402dp the capsule cut Birchas Hamazon to
  // "Birchas Ha…". (The test font is wider, so a shorter name stands in.)
  testWidgets("a glass bar leaves room for the prayer's name", (t) async {
    debugLiquidGlass = true;
    addTearDown(() => debugLiquidGlass = null);
    t.view.physicalSize = const Size(402, 874);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: buildTheme(const AppSettings(), Brightness.light),
      home: Builder(builder: (context) => Scaffold(
        appBar: GlassAppBar(leading: const BackButton(), title: const Text('Shacharis'), actions: fitBarActions(context, 'Shacharis', spare: const [1, 0, 2], [
          for (var i = 0; i < 4; i++) BarTool(tooltip: '$i', icon: const Icon(Icons.link), onPressed: () {}),
        ])),
      )),
    ));
    final p = t.renderObject<RenderParagraph>(find.descendant(of: find.text('Shacharis'), matching: find.byType(RichText)));
    expect(p.didExceedMaxLines, isFalse);
    expect(p.size.width, greaterThanOrEqualTo(p.getMaxIntrinsicWidth(double.infinity) - 0.5));
  });

  testWidgets('the status bar is dark on light glass bars, light on dark ones', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      for (final b in Brightness.values) {
        expect(buildTheme(const AppSettings(), b).appBarTheme.systemOverlayStyle,
            b == Brightness.light ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light);
      }
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
