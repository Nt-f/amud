import 'dart:io';

import 'package:amud/core/adaptive.dart';
import 'package:amud/core/glass.dart';
import 'package:amud/core/l10n.dart';
import 'package:amud/core/native.dart';
import 'package:amud/core/providers.dart';
import 'package:amud/core/search.dart';
import 'package:amud/core/settings.dart';
import 'package:amud/core/storage.dart';
import 'package:amud/core/text_report.dart';
import 'package:amud/core/theme.dart';
import 'package:amud/features/alerts/alert_editor.dart';
import 'package:amud/features/alerts/alerts_screen.dart';
import 'package:amud/features/calendar/calendar_screen.dart';
import 'package:amud/features/home/card_registry.dart';
import 'package:amud/features/home/cards/builtin_cards.dart';
import 'package:amud/features/home/home_screen.dart';
import 'package:amud/features/integrations/seasonal_windows.dart';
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
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebcal/hebcal.dart';
import 'package:timezone/timezone.dart' as tz;

// iOS 26's controls on phones. The test host draws the package's stand-ins
// for UIKit's views; like them they can't be asked for an intrinsic size,
// so these find a control where it can't be laid out, or that doesn't fit.

Future<ProviderContainer> _phone(WidgetTester t, double width, Widget child, {double height = 900, UiLanguage lang = UiLanguage.en}) async {
  t.view.physicalSize = Size(width, height);
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = 1.3;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  _ignoreStandIns();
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

/// Two stand-ins aren't sized as UIKit's views are: a button with an icon
/// and a label is a box as wide as it is high, and a segmented control
/// enlarges its text twice. Their words running out of them say nothing
/// about the page. Every other overflow counts.
void _ignoreStandIns() {
  final report = FlutterError.onError!;
  FlutterError.onError = (d) {
    final from = d.toString(minLevel: DiagnosticLevel.debug);
    if (from.contains('overflowed') && RegExp(r'cupertino_native_better\S*/components/(button|segmented_control)\.dart').hasMatch(from)) return;
    report(d);
  };
  addTearDown(() => FlutterError.onError = report);
}

Widget _opens(void Function(BuildContext, WidgetRef) open) => Scaffold(
      body: Consumer(builder: (context, ref, _) => Center(child: TextButton(onPressed: () => open(context, ref), child: const Text('open')))),
    );

/// No Material control left on the page.
void _onlyNative() {
  for (final type in [FilledButton, OutlinedButton, IconButton, Switch, Slider, SnackBar, AlertDialog, FloatingActionButton, TabBar, ActionChip, FilterChip, Checkbox]) {
    expect(find.byType(type), findsNothing, reason: '$type');
  }
  expect(find.byWidgetPredicate((w) => w is SegmentedButton || w is DropdownButton || w is PopupMenuButton || w is DropdownMenu), findsNothing);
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
    'a date': (c, ref) => showNativeDatePicker(
        context: c, initialDate: DateTime(2026, 12, 18), firstDate: DateTime(1800), lastDate: DateTime(2200)),
  };
  for (final MapEntry(key: name, value: open) in modals.entries) {
    for (final (width, lang) in [(360.0, UiLanguage.en), (320.0, UiLanguage.yi)]) {
      testWidgets('$name at ${width}dp in ${lang.name} opens on glass, with native controls', variant: _iOS, (t) async {
        await _phone(t, width, _opens(open), lang: lang);
        await t.tap(find.text('open'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 500));
        expect(t.takeException(), isNull);
        expect(find.byType(LiquidGlassContainer), findsWidgets);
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
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byType(NativeDialog), findsNothing);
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
    expect(find.byType(CNSegmentedControl), findsOneWidget);
    await t.tap(find.text('On'));
    expect(picked, 'b');
    await _phone(t, 360, page([for (final l in ['a', 'b', 'c', 'd']) (l, 'A long label $l')], 'c'));
    expect(t.widget<CNPopUpButton<int>>(find.byType(CNPopUpButton<int>)).value, 2);
    // None chosen: the menu says so rather than showing the first.
    await _phone(t, 360, page([for (final l in ['a', 'b', 'c', 'd']) (l, 'A long label $l')], null));
    final menu = t.widget<CNPopUpButton<int>>(find.byType(CNPopUpButton<int>));
    expect(menu.value, -1);
    expect((menu.items.first as CNPopUpButtonItem<int>).label, '—');
    expect(t.takeException(), isNull);
  });

  testWidgets('the search field: what\'s typed is kept, and a search from elsewhere is shown', variant: _iOS, (t) async {
    final c = await _phone(t, 320, const Scaffold(body: PageSearchBar(page: 'x', hint: 'Search')));
    expect(find.byType(CNSearchBar), findsOneWidget);
    t.widget<CNSearchBar>(find.byType(CNSearchBar)).onChanged!('shema');
    await t.pump();
    expect(c.read(pageSearchProvider('x')), 'shema');
    c.read(pageSearchProvider('x').notifier).state = 'hallel';
    await t.pump();
    await t.pump();
    expect(find.text('hallel'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets("Home's search keeps the colours it's typed in, over what they were made for", variant: _iOS, (t) async {
    final c = await _phone(t, 402, const HomeScreen());
    CNSearchBar bar() => t.widget<CNSearchBar>(find.byType(CNSearchBar));
    expect(bar().textColor, Colors.white);
    final field = t.state(find.byType(CNSearchBar));
    bar().onChanged!('hallel');
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(c.read(pageSearchProvider('home')), 'hallel');
    expect(t.state(find.byType(CNSearchBar)), same(field), reason: 'the keyboard would go');
    expect(bar().textColor, Colors.white);
    expect(t.widget<GlassBackdrop>(find.byType(GlassBackdrop)).color!.computeLuminance(), lessThan(0.18));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 20));
  });

  testWidgets('elsewhere the controls are Material\'s', (t) async {
    debugLiquidGlass = null;
    debugNativeControls = null;
    await _phone(t, 360, const AlertsScreen());
    expect(find.byType(FloatingActionButton), findsOneWidget);
    expect(find.byType(CNButton), findsNothing);
  });
}
