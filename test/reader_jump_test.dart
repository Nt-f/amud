import 'dart:io';

import 'package:amud/core/focus_mode.dart';
import 'package:amud/core/glass.dart';
import 'package:amud/core/keypad.dart';
import 'package:amud/core/l10n.dart';
import 'package:amud/core/page_swipe.dart';
import 'package:amud/core/providers.dart';
import 'package:amud/core/settings.dart';
import 'package:amud/core/storage.dart';
import 'package:amud/core/theme.dart';
import 'package:amud/features/siddur/reader_jump.dart';
import 'package:amud/features/siddur/reader_screen.dart';
import 'package:amud/features/siddur/siddur_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebcal/hebcal.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

/// The jump bar's points, reading [node] of [book] on a Tuesday (or [date]) with
/// [settings]; "| " marks one set off as a new part.
Future<List<String>> _chips(WidgetTester t, AppSettings settings, {String node = 'Weekday/Shacharit', String book = 'Siddur Ashkenaz', HDate? date}) async {
  t.view.physicalSize = const Size(360, 900);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  late Storage storage;
  await t.runAsync(() async {
    final dir = await Directory.systemTemp.createTemp('jump');
    addTearDown(() => dir.delete(recursive: true));
    storage = await Storage.openAt(dir.path, name: 'jump');
  });
  final c = ProviderContainer(overrides: [storageProvider.overrideWithValue(storage)]);
  addTearDown(c.dispose);
  c.read(settingsProvider.notifier).update((_) => settings.copyWith(readerCompass: false));
  // An ordinary Tuesday: 16 Cheshvan 5787, 27 October 2026.
  final tuesday = HDate(16, Months.cheshvan, 5787);
  expect(tuesday.getDay(), 2);
  c.read(readerDateProvider.notifier).state = date ?? tuesday;
  await t.runAsync(() async {
    await c.read(bookIndexProvider(book).future);
    await c.read(versionSelectionProvider(book).future);
    await c.read(resolverProvider(book).future);
  });
  await t.pumpWidget(UncontrolledProviderScope(
    container: c,
    child: MaterialApp(
      theme: buildTheme(const AppSettings(), Brightness.light),
      builder: (context, w) => AppText(lang: UiLanguage.en, ashkenazi: settings.ashkenaziSpelling, child: w!),
      home: ReaderScreen(book: book, nodeId: node),
    ),
  ));
  for (var i = 0; i < 20 && find.byType(ReaderJumpBar).evaluate().isEmpty; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await t.pump();
  }
  final bar = find.byType(ReaderJumpBar);
  expect(bar, findsOneWidget);
  final points = t.widget<ReaderJumpBar>(bar).points;
  final chips = t.widgetList<ChoiceChip>(find.descendant(of: bar, matching: find.byType(ChoiceChip))).toList();
  expect(chips, hasLength(points.length));
  return [
    for (final (i, p) in points.indexed) '${p.part ? '| ' : ''}${(chips[i].label as Text).data}',
  ];
}

void main() {
  test('Shomer Yisrael is not Sefirat HaOmer', () {
    expect(keyPointFor('Shomer Yisrael'), isNull);
    expect(keyPointFor('Sefirat HaOmer')?.$1, 'Sefirat HaOmer');
    expect(keyPointFor('Counting of the Omer')?.$1, 'Sefirat HaOmer');
    expect(keyPointFor('Weekday Maariv/Sefirat HaOmer')?.$1, 'Sefirat HaOmer');
    // Ashkenaz writes Alenu; Sefard, Aleinu.
    for (final t in ['Alenu', 'Aleinu', 'Alinu']) {
      expect(keyPointFor(t)?.$1, 'Aleinu', reason: t);
    }
  });

  test('JumpPicker: key points and every section', () {
    List<String> pick(JumpDetail d, List<(String, int, bool)> headings) {
      final p = JumpPicker(d);
      return [
        for (final (i, (en, level, leaf)) in headings.indexed)
          if (p.pick(en, en, level: level, leaf: leaf, row: i) case final j?) '${j.part ? '| ' : ''}${j.en}',
      ];
    }

    const shacharit = [
      ('Shacharit', 0, false),
      ('Preparatory Prayers', 1, false),
      ('Modeh Ani', 2, true),
      ('Korbanot', 2, false),
      ('Ketoret', 3, true),
      ('Pesukei Dezimra', 1, false),
      ('Ashrei', 2, true),
      ('Half Kaddish', 2, true),
      ('Blessings of the Shema', 1, false),
      ('First Blessing before Shema', 2, true),
      ('Shema', 2, true),
      ('Amidah', 1, false),
      ('Healing', 2, true),
      ('Post Amidah', 1, false),
      ('Tachanun', 2, false),
      ('Nefilat Apayim', 3, true),
      ('Torah Reading', 1, false),
      ('Removing the Torah from Ark', 2, false),
      ("Mourner's Kaddish", 1, true),
      ('Alenu', 1, true),
    ];
    expect(pick(JumpDetail.keyPoints, shacharit), ['Pesukei DeZimra', 'Shema', 'Shemoneh Esrei', 'Tachanun', 'Torah reading', 'Aleinu']);
    expect(pick(JumpDetail.sections, shacharit), [
      'Preparatory Prayers', 'Modeh Ani', 'Korbanot', '| Pesukei Dezimra', 'Ashrei', 'Half Kaddish', '| Blessings of the Shema',
      'First Blessing before Shema', 'Shema',
      '| Amidah', 'Healing', '| Post Amidah', 'Tachanun', '| Torah Reading', 'Removing the Torah from Ark', "Mourner's Kaddish", 'Alenu',
    ]);
  });

  Future<List<String>> prayers(WidgetTester t, String node, {String book = 'Siddur Ashkenaz', HDate? date}) => _chips(
      t, const AppSettings(titleLanguage: TitleLanguage.english, ashkenaziSpelling: false, jumpDetail: JumpDetail.parts),
      book: book, node: node, date: date);

  testWidgets('or every tefillah by name: no headings that only hold others, no blessings of the Amidah, no Kaddish', (t) async {
    expect(await prayers(t, 'Weekday/Shacharit'), [
      'Modeh Ani', 'Netilat Yadayim', 'Asher Yatzar', 'Elokai Neshama', 'Tzitzit', 'Torah Blessings', 'Tallit', 'Tefillin', 'Ma Tovu', //
      'Adon Olam', 'Yigdal', 'Morning Blessings', 'Akedah', "Le'olam Yehei Adam", 'Korbanot',
      '| Mizmor Shir', "Barukh She'amar", 'Hodu', 'Mizmor Letoda', 'Yehi Chevod', 'Ashrei', 'Psalms 146-150', 'Barukh Hashem LeOlam',
      'Vayevarech David', 'Az Yashir', 'Yishtabach',
      '| Barchu', 'Yotzer Or', 'Ahavah Rabbah', 'Shema', 'Emet VeYatziv',
      '| Shemoneh Esrei', 'Tachanun', 'Ashrei', "Lamenatze'ach", 'Uva Letzion', 'Aleinu', 'Song of the Day',
    ]);
  });

  testWidgets('every tefillah, where a siddur prints many under one heading', (t) async {
    final friday = HDate(19, Months.cheshvan, 5787);
    expect(await prayers(t, 'Shabbat Arvit', book: 'Siddur Edot HaMizrach', date: friday), [
      'Barchu', "HaMa'ariv Aravim", 'Ahavat Olam', 'Shema', 'Emet VeEmunah', 'Hashkiveinu', 'Veshamru', '| Shemoneh Esrei', 'Vayechulu', //
      'Magen Avot', 'Barchu', 'Aleinu',
    ]);
  });

  for (final (book, node) in [('Siddur Sefard', 'Shabbat Morning Services'), ('Siddur Edot HaMizrach', 'Shabbat Shacharit')]) {
    testWidgets('$book: every tefillah of Shabbat morning', (t) async {
      final bar = await prayers(t, node, book: book, date: HDate(20, Months.cheshvan, 5787));
      expect(bar, containsAllInOrder(["Barukh She'amar", 'Ashrei', 'Az Yashir', 'Nishmat', 'Shochen Ad', 'Yishtabach', '| Barchu', 'Yotzer Or',
          'Shema', '| Shemoneh Esrei', 'Torah Reading', 'Haftarah']));
      final once = bar.where((p) => p != 'Ashrei').toList(); // said again as the Torah is returned
      expect(once.toSet(), hasLength(once.length), reason: 'nothing twice: $bar');
    });
  }

  testWidgets('every tefillah of the Chabad siddur', (t) async {
    final bar = await prayers(t, 'Shacharit', book: 'Weekday Siddur Chabad');
    expect(bar, containsAllInOrder(['Modeh Ani', 'Tefillin', 'Korbanot', '| Hodu', "Barukh She'amar", '| Barchu', 'Shema', '| Shemoneh Esrei',
        'Tachanun', 'Uva Letzion', 'Aleinu']));
    // The Shema in the korbanot isn't the Shema.
    expect(bar.where((p) => p == 'Shema'), hasLength(1));
  });

  testWidgets('opened on the Amidah alone: its blessings', (t) async {
    expect(await prayers(t, 'Weekday/Shacharit/Amidah'), containsAllInOrder(['Patriarchs', 'Healing', 'Peace']));
  });

  testWidgets('on Rosh Chodesh: Hallel and Musaf once each', (t) async {
    var rc = HDate(1, Months.kislev, 5787);
    if (rc.getDay() == 6) rc = HDate(30, Months.cheshvan, 5787);
    final bar = await prayers(t, 'Weekday/Shacharit', date: rc);
    expect(bar, containsAllInOrder(['| Shemoneh Esrei', 'Hallel', 'Torah Reading', 'Musaf for Rosh Chodesh', 'Aleinu', 'Barchi Nafshi']));
    expect(bar.where((p) => p.contains('Musaf') || p.contains('Hallel') || p.contains('Shemoneh')), hasLength(3));
  });

  testWidgets('on Rosh Chodesh, every section: nothing twice in a row', (t) async {
    var rc = HDate(1, Months.kislev, 5787);
    if (rc.getDay() == 6) rc = HDate(30, Months.cheshvan, 5787);
    final every = await _chips(t, const AppSettings(titleLanguage: TitleLanguage.english, ashkenaziSpelling: false, jumpDetail: JumpDetail.sections),
        date: rc);
    expect(every, containsAllInOrder(['Hallel', 'Musaf for Rosh Chodesh', 'Kedushah', 'Barchi Nafshi']));
    for (var i = 1; i < every.length; i++) {
      expect(every[i].replaceFirst('| ', ''), isNot(every[i - 1].replaceFirst('| ', '')), reason: every[i]);
    }
  });

  testWidgets('the jump bar offers the key points', (t) async {
    final key = await _chips(t, const AppSettings(titleLanguage: TitleLanguage.english, ashkenaziSpelling: false));
    expect(key, containsAllInOrder(['Pesukei DeZimra', 'Shema', 'Shemoneh Esrei', 'Aleinu']));
    expect(key, isNot(contains('Tefillin')));
  });

  testWidgets("with the jump bar, a swipe doesn't turn to another section", (t) async {
    await _chips(t, const AppSettings(titleLanguage: TitleLanguage.english, ashkenaziSpelling: false));
    final swipe = t.widget<PageSwipe>(find.byType(PageSwipe));
    expect(swipe.onNext, isNull);
    expect(swipe.onPrevious, isNull);
  });

  testWidgets('or every section of the service', (t) async {
    final every = await _chips(t, const AppSettings(titleLanguage: TitleLanguage.english, ashkenaziSpelling: false, jumpDetail: JumpDetail.sections));
    expect(every, containsAllInOrder(['Preparatory Prayers', 'Modeh Ani', 'Tallit', 'Tefillin', '| Pesukei Dezimra', "Barukh She'amar",
        'Psalm 146', 'Yishtabach', '| Blessings of the Shema', 'Shema', '| Amidah', 'Patriarchs', 'Kedushah', 'Healing', 'Modim DeRabbanan',
        'Birkat Kohanim', 'Peace', '| Post Amidah', 'Tachanun', '| Concluding Prayers', 'Alenu', 'Song of the Day']));
    expect(every.where((p) => p.startsWith('| ')), hasLength(5));
    // Not said on an ordinary Tuesday: hidden, so not in the bar either.
    expect(every, isNot(contains('Avinu Malkenu')));
    expect(every, isNot(contains('Barchi Nafshi')));
    expect(every, isNot(contains('Birkat Hagomel')));
    expect(every.length, greaterThan(40));
    // Not the pieces inside a section: the Korbanot is one place.
    expect(every, contains('Korbanot'));
    expect(every, isNot(contains('Ketoret')));
    expect(every, isNot(contains('Nefilat Apayim')));
  });

  testWidgets('every psalm of Pesukei DeZimra, opened by itself, without dividers', (t) async {
    final psalms = await _chips(t, const AppSettings(ashkenaziSpelling: false, jumpDetail: JumpDetail.sections),
        node: 'Weekday/Shacharit/Pesukei Dezimra');
    expect(psalms, containsAllInOrder(["Barukh She'amar", 'Hodu', 'Ashrei', 'Psalm 150', 'Az Yashir', 'Yishtabach']));
    expect(psalms.where((p) => p.startsWith('| ')), isEmpty);
  });

  testWidgets('every section, in the Ashkenazi spelling', (t) async {
    final ashkenazi = await _chips(t, const AppSettings(titleLanguage: TitleLanguage.english, jumpDetail: JumpDetail.sections, ashkenaziSpelling: true));
    expect(ashkenazi, containsAllInOrder(['Netilas Yadayim', 'Tzitzis', 'Tallis', 'Tefillin', 'Birchas Kohanim']));
  });

  testWidgets('Sefard Mincha: a section for each unit, like Ashkenaz', (t) async {
    final key = await _chips(t, const AppSettings(titleLanguage: TitleLanguage.english, ashkenaziSpelling: false),
        book: 'Siddur Sefard', node: 'Weekday Mincha');
    expect(key, containsAllInOrder(['Shemoneh Esrei', 'Tachanun', 'Aleinu']));
  });

  for (final (book, node) in [('Siddur Ashkenaz', 'Weekday/Minchah'), ('Siddur Sefard', 'Weekday Mincha')]) {
    for (final fast in [true, false]) {
      testWidgets('$book Mincha: Avinu Malkeinu is ${fast ? '' : 'not '}in the bar on ${fast ? 'a fast' : 'an ordinary'} day', (t) async {
        final bar = await _chips(t, const AppSettings(titleLanguage: TitleLanguage.english, ashkenaziSpelling: false),
            book: book, node: node, date: fast ? HDate(10, Months.tevet, 5787) : null);
        if (fast) {
          expect(bar, containsAllInOrder(['Shemoneh Esrei', 'Avinu Malkeinu', 'Tachanun', 'Aleinu']));
        } else {
          expect(bar, isNot(contains('Avinu Malkeinu')));
        }
      });
    }
  }

  testWidgets('Sefard Mincha: every unit in the bar', (t) async {
    final every = await _chips(t, const AppSettings(titleLanguage: TitleLanguage.english, ashkenaziSpelling: false, jumpDetail: JumpDetail.sections),
        book: 'Siddur Sefard', node: 'Weekday Mincha');
    expect(every, containsAllInOrder(['Korbanot', 'Ashrei', '| Amidah', 'Patriarchs', 'Kedushah', 'Thanksgiving', 'Modim DeRabbanan', 'Peace',
        'Concluding Passage', 'Tachanun', 'Kaddish Shalem', 'Aleinu', "Mourner's Kaddish"]));
    expect(every, isNot(contains('Avinu Malkeinu')));
  });

  testWidgets("a keypad's side keys go from one part of the service to the next, not to another prayer", (t) async {
    t.view.physicalSize = const Size(240, 320);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    late Storage storage;
    await t.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('jumpkeys');
      addTearDown(() => dir.delete(recursive: true));
      storage = await Storage.openAt(dir.path, name: 'jumpkeys');
    });
    const book = 'Siddur Ashkenaz';
    final c = ProviderContainer(overrides: [storageProvider.overrideWithValue(storage), keypadModeProvider.overrideWithValue(true)]);
    addTearDown(c.dispose);
    c.read(settingsProvider.notifier).update((s) => s.copyWith(readerCompass: false, titleLanguage: TitleLanguage.english));
    c.read(readerDateProvider.notifier).state = HDate(16, Months.cheshvan, 5787);
    await t.runAsync(() async {
      await c.read(bookIndexProvider(book).future);
      await c.read(versionSelectionProvider(book).future);
      await c.read(resolverProvider(book).future);
    });
    await t.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp(
        theme: buildTheme(const AppSettings(), Brightness.light),
        builder: (context, w) => AppText(
          lang: UiLanguage.en,
          ashkenazi: false,
          child: KeypadLayer(appMenu: (_) => [KeypadMenuItem('Zmanim', () {})], onBack: () {}, child: w!),
        ),
        home: const ReaderScreen(book: book, nodeId: 'Weekday/Shacharit'),
      ),
    ));
    for (var i = 0; i < 20 && find.byType(ReaderJumpBar).evaluate().isEmpty; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await t.pump();
    }
    int active() => t.widget<ReaderJumpBar>(find.byType(ReaderJumpBar)).active;
    expect(active(), -1);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await t.pumpAndSettle();
    expect(active(), 0);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await t.pumpAndSettle();
    expect(active(), 1);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await t.pumpAndSettle();
    expect(active(), 0);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await t.pumpAndSettle();
    expect(active(), -1, reason: 'back from the first part, to the top');
    expect(t.takeException(), isNull, reason: 'no turn to another prayer (there is no router here to turn with)');
    // The left soft key: the reader's own menu, then the app's.
    await t.sendKeyEvent(LogicalKeyboardKey.contextMenu);
    await t.pumpAndSettle();
    final menu = find.byType(Dialog);
    final list = find.descendant(of: menu, matching: find.byType(Scrollable));
    for (final label in ['Shacharit', 'Focus mode', 'Larger text', 'Why today?', 'Go to', 'Zmanim']) {
      final item = find.descendant(of: menu, matching: find.textContaining(label));
      if (item.evaluate().isEmpty) await t.scrollUntilVisible(item, 100, scrollable: list);
      expect(item, findsWidgets, reason: label);
    }
    await t.sendKeyEvent(LogicalKeyboardKey.contextMenu);
    await t.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets('on iOS 26 the text scrolls under the bars, and a key point lands below them', (t) async {
    debugLiquidGlass = true;
    addTearDown(() => debugLiquidGlass = null);
    await _chips(t, const AppSettings(titleLanguage: TitleLanguage.english, ashkenaziSpelling: false));
    await t.pump();
    final bars = t.getRect(find.ancestor(of: find.byType(ReaderJumpBar), matching: find.byType(Column)).first);
    final list = find.byType(ScrollablePositionedList);
    // The text runs from the top of the screen, under one sheet of glass.
    expect(t.getRect(list).top, 0);
    expect(find.descendant(of: find.byType(ReaderFrame), matching: find.byType(GlassBackdrop)), findsNWidgets(2), reason: 'the bars, and the status bar in focus mode');
    expect(t.widget<Material>(find.descendant(of: find.byType(ReaderJumpBar), matching: find.byType(Material)).first).color, Colors.transparent);
    // Its first line starts below the bars.
    final first = find.descendant(of: list, matching: find.byType(Text)).first;
    expect(t.getRect(first).top, greaterThanOrEqualTo(bars.bottom));
    // Jumping to the Shema: it lands below the bars, and its chip is marked.
    final chip = find.descendant(of: find.byType(ReaderJumpBar), matching: find.widgetWithText(ChoiceChip, 'Shema'));
    await t.tap(chip);
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(t.takeException(), isNull);
    expect(t.widget<ChoiceChip>(chip).selected, isTrue);
    // The row it goes to opens with the part's heading.
    final heading = find.descendant(of: list, matching: find.text('Blessings of the Shema', findRichText: true));
    expect(heading, findsOneWidget);
    final top = t.getRect(heading).top;
    expect(top, greaterThanOrEqualTo(bars.bottom));
    expect(top, lessThan(bars.bottom + 80));
  });

  testWidgets('on iOS 26 focus mode gives the text the bars\' room, at the start and after a jump', (t) async {
    debugLiquidGlass = true;
    addTearDown(() => debugLiquidGlass = null);
    await _chips(t, const AppSettings(titleLanguage: TitleLanguage.english, ashkenaziSpelling: false));
    await t.pump();
    final c = ProviderScope.containerOf(t.element(find.byType(ReaderFrame)));
    final list = find.byType(ScrollablePositionedList);
    Future<void> focus(bool on) async {
      c.read(focusModeProvider.notifier).state = on;
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 60));
      }
    }

    final first = find.descendant(of: list, matching: find.byType(Text)).first;
    final top = t.getRect(first).top;
    await focus(true);
    expect(t.getRect(first).top, lessThan(top - 40));
    expect(t.getRect(first).top, lessThan(40));
    await focus(false);
    expect(t.getRect(first).top, moreOrLessEquals(top, epsilon: 0.5));

    // After a jump the line under the bars stays put both ways.
    await t.tap(find.descendant(of: find.byType(ReaderJumpBar), matching: find.widgetWithText(ChoiceChip, 'Shema')));
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    final heading = find.descendant(of: list, matching: find.text('Blessings of the Shema', findRichText: true));
    final at = t.getRect(heading).top;
    await focus(true);
    expect(t.getRect(heading).top, moreOrLessEquals(at, epsilon: 0.5));
    await focus(false);
    expect(t.getRect(heading).top, moreOrLessEquals(at, epsilon: 0.5));
    expect(t.takeException(), isNull);
  });

  testWidgets('elsewhere the bars sit above the text', (t) async {
    await _chips(t, const AppSettings(titleLanguage: TitleLanguage.english, ashkenaziSpelling: false));
    final bars = t.getRect(find.ancestor(of: find.byType(ReaderJumpBar), matching: find.byType(Column)).first);
    expect(t.getRect(find.byType(ScrollablePositionedList)).top, bars.bottom);
    expect(find.byType(GlassBackdrop), findsNothing);
  });
}
