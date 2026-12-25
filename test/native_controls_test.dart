import 'dart:async';
import 'dart:io';

import 'package:amud/core/adaptive.dart';
import 'package:amud/core/glass_sheet.dart';
import 'package:amud/core/glass_tab_bar.dart';
import 'package:amud/core/l10n.dart';
import 'package:amud/core/native.dart';
import 'package:amud/core/providers.dart';
import 'package:amud/core/search.dart';
import 'package:amud/core/settings.dart';
import 'package:amud/core/storage.dart';
import 'package:amud/core/text_report.dart';
import 'package:amud/core/theme.dart';
import 'package:amud/features/alerts/alert_editor.dart';
import 'package:amud/features/alerts/alerts.dart';
import 'package:amud/features/alerts/alerts_screen.dart';
import 'package:amud/features/alerts/notification_backend.dart';
import 'package:amud/features/calendar/calendar_screen.dart';
import 'package:amud/features/home/card_registry.dart';
import 'package:amud/features/home/cards/builtin_cards.dart';
import 'package:amud/features/home/home_screen.dart';
import 'package:amud/features/integrations/seasonal_windows.dart';
import 'package:amud/features/personal_dates/personal_dates.dart';
import 'package:amud/features/personal_dates/personal_dates_screen.dart';
import 'package:amud/features/settings/font_gallery_screen.dart';
import 'package:amud/features/settings/nav_tabs_screen.dart';
import 'package:amud/features/settings/settings_screen.dart';
import 'package:amud/features/setup/setup_screen.dart';
import 'package:amud/features/shiurim/shiurim_screen.dart';
import 'package:amud/features/siddur/meein_shalosh_screen.dart';
import 'package:amud/features/tehillim/tehillim_reader.dart';
import 'package:amud/features/tehillim/tehillim_screen.dart';
import 'package:amud/features/zmanim/custom_zman_editor.dart';
import 'package:amud/features/zmanim/zmanim_screen.dart';
import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebcal/hebcal.dart';
import 'package:timezone/timezone.dart' as tz;

// iOS 26's controls on phones.

Future<ProviderContainer> _phone(WidgetTester t, double width, Widget child, {double height = 900, UiLanguage lang = UiLanguage.en, List<Override> more = const []}) async {
  t.view.physicalSize = Size(width, height);
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = 1.3;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  late Storage storage;
  await t.runAsync(() async {
    final dir = await Directory.systemTemp.createTemp('native');
    addTearDown(() => dir.delete(recursive: true));
    storage = await Storage.openAt(dir.path, name: 'native');
  });
  final registry = CardRegistry();
  registerBuiltInCards(registry);
  registerSeasonalCards(registry);
  final c = ProviderContainer(overrides: [
    storageProvider.overrideWithValue(storage),
    nowProvider.overrideWith((ref) => Stream.value(tz.TZDateTime(tz.getLocation('America/New_York'), 2026, 12, 18, 10))),
    cardRegistryProvider.overrideWithValue(registry),
    ...more,
  ]);
  addTearDown(c.dispose);
  await t.pumpWidget(UncontrolledProviderScope(
    container: c,
    child: MaterialApp(
      theme: buildTheme(const AppSettings(), Brightness.light),
      builder: (context, w) => AppText(lang: lang, ashkenazi: true, child: w!),
      home: child,
    ),
  ));
  await t.pump(const Duration(milliseconds: 100));
  return c;
}

/// iOS asks, and nobody answers.
class _Unanswered implements NotificationBackend {
  bool asked = false;
  @override
  Future<bool> requestPermission({bool exact = false}) {
    asked = true;
    return Completer<bool>().future;
  }

  @override
  Future<void> replaceAll(List<PlannedNotification> plan, {bool exact = false}) async {}
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

Widget _opens(void Function(BuildContext, WidgetRef) open) => Scaffold(
      body: Consumer(builder: (context, ref, _) => Center(child: TextButton(onPressed: () => open(context, ref), child: const Text('open')))),
    );

/// No Material control left on the page, and no view of UIKit's in it: each
/// one is composited apart from the page on every frame, and a page full of
/// them stutters.
void _onlyNative() {
  for (final type in [FilledButton, OutlinedButton, IconButton, Switch, Slider, SnackBar, AlertDialog, FloatingActionButton, TabBar, ActionChip, FilterChip, Checkbox]) {
    expect(find.byType(type), findsNothing, reason: '$type');
  }
  expect(find.byWidgetPredicate((w) => w is SegmentedButton || w is DropdownButton || w is PopupMenuButton || w is DropdownMenu), findsNothing);
  expect(find.byWidgetPredicate((w) => w is UiKitView || w is LiquidGlassContainer || RegExp(r'^CN[A-Z]').hasMatch('${w.runtimeType}')), findsNothing);
}

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

void main() {
  setUpAll(initHebcal);
  setUp(() {
    debugLiquidGlass = true;
    debugNativeControls = true;
  });
  tearDown(() {
    debugLiquidGlass = null;
    debugNativeControls = null;
  });

  final screens = <String, Widget Function()>{
    'Settings': () => const SettingsScreen(),
    'Zman alerts': () => const AlertsScreen(),
    'Personal dates': () => const PersonalDatesScreen(),
    'Hebrew fonts': () => const FontGalleryScreen(),
    'Navigation bar': () => const NavTabsScreen(),
    'Setup': () => const SetupScreen(),
    'Shiurim': () => const ShiurimScreen(),
    "Me'ein Shalosh": () => const MeeinShaloshScreen(),
    'Tehillim': () => const TehillimScreen(),
    'Zmanim': () => const ZmanimScreen(),
    'Home': () => const HomeScreen(),
    'Calendar': () => const CalendarScreen(),
    'Custom rules': () => const CustomRulesScreen(),
    'the shiurim converter': () => const Scaffold(body: SingleChildScrollView(child: ShiurimConverter())),
  };
  for (final MapEntry(key: name, value: screen) in screens.entries) {
    for (final (width, lang) in [(360.0, UiLanguage.en), (320.0, UiLanguage.yi)]) {
      testWidgets('$name at ${width}dp in ${lang.name}: only native controls, all laid out', variant: _iOS, (t) async {
        await _phone(t, width, screen(), lang: lang);
        expect(t.takeException(), isNull);
        _onlyNative();
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 20));
      });
    }
  }

  final modals = <String, void Function(BuildContext, WidgetRef)>{
    'the alert editor': (c, ref) => showAlertEditor(c, ref),
    'the zman editor': (c, ref) => showCustomZmanEditor(c, ref),
    'Tehillim settings': (c, ref) => showTehillimSettings(c),
    'a report': (c, ref) => showNativeDialog<void>(
        context: c, builder: (_) => const TextReportDialog(text: 'ברוך', label: 'Shacharit', location: 'x')),
  };
  for (final MapEntry(key: name, value: open) in modals.entries) {
    for (final (width, lang) in [(360.0, UiLanguage.en), (320.0, UiLanguage.yi)]) {
      testWidgets('$name at ${width}dp in ${lang.name} opens on glass, with native controls', variant: _iOS, (t) async {
        await _phone(t, width, _opens(open), lang: lang);
        await t.tap(find.text('open'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 500));
        expect(t.takeException(), isNull);
        expect(ModalRoute.of(t.element(find.byWidgetPredicate((w) => w is SingleChildScrollView || w is ListView).last)), isA<GlassSheetRoute<dynamic>>());
        _onlyNative();
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 20));
      });
    }
  }

  testWidgets('adding a personal date: the form fits, and Cancel closes it', variant: _iOS, (t) async {
    await _phone(t, 320, const PersonalDatesScreen());
    await t.tap(find.byType(NativeFab));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(t.takeException(), isNull);
    expect(find.byType(NativeDialog), findsOneWidget);
    _onlyNative();
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(find.byType(NativeDialog), findsNothing);
  });

  testWidgets('a personal date is saved before the question about notifications is answered', variant: _iOS, (t) async {
    final backend = _Unanswered();
    final c = await _phone(t, 360, const PersonalDatesScreen(), more: [notificationBackendProvider.overrideWithValue(backend)]);
    await t.tap(find.byType(NativeFab));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).first, 'Test');
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(backend.asked, isTrue);
    expect(c.read(personalDatesProvider).single.name, 'Test');
    expect(find.text('Test'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    c.dispose();
  });

  for (final native in [true, false]) {
    testWidgets('a form closed while its keyboard is up: its fields live until it has gone (native: $native)', variant: _iOS, (t) async {
      debugNativeControls = native;
      await _phone(t, 360, const PersonalDatesScreen());
      await t.tap(find.byType(NativeFab));
      await t.pumpAndSettle();
      t.view.viewInsets = const FakeViewPadding(bottom: 300);
      await t.enterText(find.byType(TextField).first, 'Test');
      await t.pump();
      await t.tap(find.text('Cancel'));
      await t.pump();
      // The keyboard goes down while the form does, and lays it out again.
      for (final inset in [200.0, 100.0, 0.0]) {
        t.view.viewInsets = FakeViewPadding(bottom: inset);
        await t.pump(const Duration(milliseconds: 40));
        expect(t.takeException(), isNull);
      }
      await t.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('the calendar starts right under the weekdays, not a status bar below them', variant: _iOS, (t) async {
    await _phone(t, 402, const CalendarScreen());
    t.view.padding = const FakeViewPadding(top: 62, bottom: 34);
    await t.pump();
    final grid = t.widget<GridView>(find.byType(GridView));
    expect(grid.padding, EdgeInsets.zero);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 20));
  });

  testWidgets('choices: segments where the labels fit, a pop-up menu where they don\'t', variant: _iOS, (t) async {
    var picked = 'a';
    Widget page(List<(String, String)> options, String? selected) => Scaffold(
        body: ChoiceChips<String>(options: options, selected: selected, onChanged: (v) => picked = v));
    await _phone(t, 360, page([('a', 'Off'), ('b', 'On')], 'a'));
    expect(find.byType(CupertinoSlidingSegmentedControl<int>), findsOneWidget);
    await t.tap(find.text('On'));
    await t.pumpAndSettle();
    expect(picked, 'b');
    final long = [for (final l in ['a', 'b', 'c', 'd']) (l, 'A long label $l')];
    await _phone(t, 360, page(long, 'c'));
    expect(find.text('A long label c'), findsOneWidget);
    // UIKit's menu is asked for, and its choice comes back.
    const channel = MethodChannel('cn_context_menu');
    MethodCall? asked;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      asked = call;
      return [3];
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    await t.tap(find.text('A long label c'));
    await t.pumpAndSettle();
    expect(asked?.method, 'show');
    expect(picked, 'd');
    // None chosen: the menu says so rather than showing the first.
    await _phone(t, 360, page(long, null));
    expect(find.text('—'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('the search field: what\'s typed is kept, and a search from elsewhere is shown', variant: _iOS, (t) async {
    final c = await _phone(t, 320, const Scaffold(body: PageSearchBar(page: 'x', hint: 'Search')));
    await t.enterText(find.byType(CupertinoSearchTextField), 'shema');
    await t.pump();
    expect(c.read(pageSearchProvider('x')), 'shema');
    c.read(pageSearchProvider('x').notifier).state = 'hallel';
    await t.pump();
    await t.pump();
    expect(find.text('hallel'), findsOneWidget);
    await t.tap(find.byIcon(CupertinoIcons.xmark_circle_fill));
    await t.pump();
    expect(c.read(pageSearchProvider('x')), '');
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets("Home's search is read over the sky and over the results, and keeps its keyboard", variant: _iOS, (t) async {
    final c = await _phone(t, 402, const HomeScreen());
    CupertinoSearchTextField bar() => t.widget(find.byType(CupertinoSearchTextField));
    expect(bar().style!.color, Colors.white);
    final field = t.state(find.byType(CupertinoSearchTextField));
    await t.enterText(find.byType(CupertinoSearchTextField), 'hallel');
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(c.read(pageSearchProvider('home')), 'hallel');
    expect(t.state(find.byType(CupertinoSearchTextField)), same(field), reason: 'the keyboard would go');
    expect(bar().style!.color!.computeLuminance(), lessThan(0.18), reason: 'on the light page of results');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 20));
  });

  for (final (width, lang) in [(402.0, UiLanguage.en), (320.0, UiLanguage.en), (320.0, UiLanguage.yi)]) {
    testWidgets('a date at ${width}dp in ${lang.name}: a day picked, a month stepped to, one far off, and none', variant: _iOS, (t) async {
      Object? got = 'nothing';
      await _phone(t, width, lang: lang, _opens((c, _) async => got = await showNativeDatePicker(
          context: c, initialDate: DateTime(2026, 12, 18, 23, 30), firstDate: DateTime(1800), lastDate: DateTime(2200))));
      final done = lang == UiLanguage.en ? 'Done' : AppText.of(t.element(find.text('open'))).tr('Done');
      Future<void> open() async {
        await t.tap(find.text('open'));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      }

      await open();
      _onlyNative();
      await t.tap(find.text('8'));
      await t.pump();
      await t.tap(find.text(done));
      await t.pumpAndSettle();
      expect(got, DateTime(2026, 12, 8));

      await open();
      await t.tap(find.byIcon(CupertinoIcons.chevron_back));
      await t.pumpAndSettle();
      await t.tap(find.text('30'));
      await t.tap(find.text(done));
      await t.pumpAndSettle();
      expect(got, DateTime(2026, 11, 30));

      await open();
      final wheels = find.byType(CupertinoDatePicker);
      await t.tap(find.byIcon(CupertinoIcons.chevron_forward).first);
      await t.pumpAndSettle();
      expect(wheels, findsOneWidget);
      t.widget<CupertinoDatePicker>(wheels).onDateTimeChanged(DateTime(1950, 2));
      await t.pump();
      await t.tap(find.text(done));
      await t.pumpAndSettle();
      expect(got, DateTime(1950, 2, 18));

      // Pulled away by the calendar itself.
      await open();
      await t.fling(find.text('15'), const Offset(0, 200), 1500);
      await t.pumpAndSettle();
      expect(got, isNull);
      expect(find.text(done), findsNothing);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('a sheet follows a finger anywhere on it; its list scrolls first', variant: _iOS, (t) async {
    await _phone(t, 402, _opens((c, _) => showNativeSheet<void>(
        context: c,
        isScrollControlled: true,
        builder: (_) => ListView(shrinkWrap: true, children: [for (var i = 0; i < 60; i++) SizedBox(height: 40, child: Text('row $i'))]))));
    Future<void> open() async {
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      expect(find.text('row 1'), findsOneWidget);
    }

    await open();
    final top = t.getTopLeft(find.text('row 1')).dy;
    // The list moves up, not the sheet.
    await t.drag(find.text('row 9'), const Offset(0, -200));
    await t.pumpAndSettle();
    expect(find.text('row 1').hitTestable(), findsNothing);
    // Down again to its start: the sheet stays.
    await t.drag(find.text('row 9'), const Offset(0, 200));
    await t.pumpAndSettle();
    expect(t.getTopLeft(find.text('row 1')).dy, closeTo(top, 1));
    // From there the sheet comes with the finger, and a small pull is let back.
    final g = await t.startGesture(t.getCenter(find.text('row 5')));
    await g.moveBy(const Offset(0, 30));
    await g.moveBy(const Offset(0, 90));
    await t.pump();
    expect(t.getTopLeft(find.text('row 1')).dy, greaterThan(top + 80));
    // Up past the top: what's left scrolls the list.
    await g.moveBy(const Offset(0, -200));
    await t.pump();
    expect(find.text('row 0').hitTestable(), findsNothing);
    await g.moveBy(const Offset(0, 300));
    await t.pump(const Duration(milliseconds: 300));
    await g.moveBy(const Offset(0, -150));
    await t.pump(const Duration(milliseconds: 300));
    await g.up();
    await t.pumpAndSettle();
    expect(t.getTopLeft(find.text('row 1')).dy, closeTo(top, 1));
    // A flick sends it away.
    await t.fling(find.text('row 5'), const Offset(0, 150), 1200);
    await t.pumpAndSettle();
    expect(find.text('row 1'), findsNothing);
    // So does a long slow pull, by the edge of the sheet as well.
    await open();
    await t.timedDragFrom(Offset(200, t.getTopLeft(find.text('row 0')).dy - 6), const Offset(0, 500), const Duration(seconds: 2));
    await t.pumpAndSettle();
    expect(find.text('row 1'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('the tab bar: every name whole on a narrow phone, and a tap opens the tab', variant: _iOS, (t) async {
    for (final (width, lang) in [(360.0, UiLanguage.en), (320.0, UiLanguage.yi)]) {
      int? went;
      await _phone(t, width, lang: lang, Builder(builder: (context) => Scaffold(
          extendBody: true,
          bottomNavigationBar: GlassTabBar(selected: 1, labels: true, onTap: (i) => went = i, items: [
            for (final id in ['home', 'siddur', 'zmanim', 'torah', 'settings', 'personal-dates'])
              (icon: NavItem.of(id)!.glassIcon(), selectedIcon: NavItem.of(id)!.glassIcon(selected: true), label: context.tr(NavItem.of(id)!.label)),
          ]))));
      expect(t.takeException(), isNull);
      await t.tap(find.byType(BooksIcon));
      expect(went, 3);
      await t.pumpAndSettle();
    }
  });

  testWidgets('elsewhere the controls are Material\'s', (t) async {
    debugLiquidGlass = null;
    debugNativeControls = null;
    await _phone(t, 360, const AlertsScreen());
    expect(find.byType(FloatingActionButton), findsOneWidget);
    expect(find.byType(CupertinoSwitch), findsNothing);
  });
}
