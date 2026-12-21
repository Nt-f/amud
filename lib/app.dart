import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/analytics.dart';
import 'features/integrations/reader_device.dart';
import 'features/personal_dates/personal_dates_screen.dart';
import 'features/js_cards/card_gallery_screen.dart';
import 'features/integrations/integrations_screen.dart';
import 'features/integrations/shared_note_screen.dart';
import 'core/format.dart';
import 'core/keypad.dart';
import 'core/l10n.dart';
import 'core/page_swipe.dart';
import 'core/providers.dart';
import 'core/settings.dart';
import 'core/theme.dart';
import 'features/alerts/alerts_screen.dart';
import 'features/calendar/calendar_screen.dart';
import 'features/home/home_screen.dart';
import 'features/learning/learning_screen.dart';
import 'features/settings/font_gallery_screen.dart';
import 'features/settings/offline_screen.dart';
import 'features/settings/sync_screen.dart';
import 'features/settings/location_screen.dart';
import 'features/settings/nav_tabs_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/shiurim/shiurim_screen.dart';
import 'features/setup/launch_animation.dart';
import 'features/setup/setup_screen.dart';
import 'features/update/update_screen.dart';
import 'features/siddur/library_screen.dart';
import 'features/siddur/meein_shalosh_screen.dart';
import 'features/siddur/reader_screen.dart';
import 'features/siddur/seasons_screen.dart';
import 'features/siddur/versions_screen.dart';
import 'features/tehillim/tehillim_data.dart';
import 'features/tehillim/tehillim_reader.dart';
import 'features/tehillim/tehillim_screen.dart';
import 'features/torah/shnayim_mikra_screen.dart';
import 'features/gemara/daf_video.dart';
import 'features/gemara/gemara_home_screen.dart';
import 'features/gemara/study_book.dart';
import 'features/gemara/gemara_reader_screen.dart';
import 'features/torah/torah_screen.dart';
import 'features/zmanim/zmanim_screen.dart';
import 'features/integrations/ask_screen.dart';
import 'features/integrations/store_scenes.dart';

final _rootKey = GlobalKey<NavigatorState>();

/// Opens [route] from outside the app: a link, a launcher shortcut, the
/// tray, a launch argument. A page above the tabs (a prayer opened on its
/// own) is pushed over whatever is open, Home on a cold start, so back and
/// the tab bar lead home; a page inside a tab is gone to.
void openFromOutside(GoRouter router, String route) {
  final first = Uri.parse(route).pathSegments.firstOrNull;
  final aboveTabs = first != null &&
      router.configuration.routes.any((r) => r is GoRoute && Uri.parse(r.path).pathSegments.firstOrNull == first);
  aboveTabs ? router.push(route) : router.go(route);
}

final routerProvider = Provider<GoRouter>((ref) => GoRouter(
      navigatorKey: _rootKey,
      // Tells the glass tab bar when a sheet or dialog covers it: UIKit
      // draws it above Flutter, so it steps aside.
      observers: [if (isLiquidGlass) CNTabBarRouteObserver(), ..._sheetObservers()],
      // The app opens on the first tab of the bar. A launch link opens over
      // it after the first frame (see openFromOutside), so back and the tab
      // bar lead somewhere.
      initialLocation: _tabRoots.elementAt(
          [for (final id in ref.read(settingsProvider).navTabs) ?NavItem.of(id)?.branch].firstOrNull ?? 0),
      // First run: walk through the main options before anything else.
      redirect: (context, state) {
        // A store screenshot's scene (only in a capture build).
        final scene = takeStoreScene(ref, state.uri);
        if (scene != null) return scene;
        final done = storeScenesEnabled || ref.read(settingsProvider).setupDone;
        final inSetup = state.matchedLocation == '/setup' || state.matchedLocation.startsWith('/settings/');
        // Tehillim moved from the Siddur tab to the Torah tab; old links still work.
        if (state.matchedLocation.startsWith('/siddur/tehillim')) {
          return state.uri.toString().replaceFirst('/siddur/tehillim', '/torah/tehillim');
        }
        return !done && !inSetup ? Uri(path: '/setup', queryParameters: {'returnTo': state.uri.toString()}).toString() : null;
      },
      routes: [
        StatefulShellRoute.indexedStack(
          // Tabs swipe only on their own first screen (never Home's):
          // deeper pages (the readers) have swipes of their own.
          builder: (context, state, shell) => AdaptiveShell(shell: shell, atTabRoot: _tabRoots.contains(state.fullPath)),
          branches: [
            StatefulShellBranch(observers: _sheetObservers(), routes: [GoRoute(path: '/', builder: (c, s) => const HomeScreen())]),
            StatefulShellBranch(observers: _sheetObservers(), routes: [
              GoRoute(
                path: '/siddur',
                builder: (c, s) => LibraryScreen(section: s.uri.queryParameters['section']),
                routes: [
                  GoRoute(path: 'seasons', builder: (c, s) => const SeasonsScreen()),
                  // Tehillim moved to the Torah tab; links saved before (shortcuts,
                  // widgets) still lead there.
                  GoRoute(
                    path: 'book/:book',
                    builder: (c, s) => BookScreen(book: s.pathParameters['book']!),
                    routes: [
                      GoRoute(
                        path: 'read',
                        builder: (c, s) => ReaderScreen(book: s.pathParameters['book']!, nodeId: s.uri.queryParameters['node'] ?? ''),
                      ),
                      GoRoute(path: 'versions', builder: (c, s) => VersionsScreen(book: s.pathParameters['book']!)),
                    ],
                  ),
                  GoRoute(path: ':nusach/:prayer', builder: (c, s) => SectionReaderScreen(
                    section: s.pathParameters['prayer']!, nusach: s.pathParameters['nusach']!)),
                ],
              ),
            ]),
            StatefulShellBranch(observers: _sheetObservers(), routes: [GoRoute(path: '/zmanim', builder: (c, s) => const ZmanimScreen())]),
            StatefulShellBranch(observers: _sheetObservers(), routes: [
              GoRoute(
                path: '/torah',
                builder: (c, s) => const TorahScreen(),
                routes: [
                  GoRoute(
                    path: 'tehillim',
                    builder: (c, s) => const TehillimScreen(),
                    routes: [
                      GoRoute(
                        path: 'read',
                        builder: (c, s) {
                          final q = s.uri.queryParameters;
                          return TehillimReaderScreen(
                            key: ValueKey(s.uri.toString()),
                            portion: Portion(q['en'] ?? 'Tehillim', q['he'] ?? 'תהלים', Portion.decode(q['p'] ?? '1')),
                          );
                        },
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'shnayim-mikra',
                    builder: (c, s) => ShnayimMikraScreen(
                      key: ValueKey(s.uri.toString()),
                      parsha: s.uri.queryParameters['parsha'],
                      year: int.tryParse(s.uri.queryParameters['year'] ?? ''),
                    ),
                    routes: [
                      GoRoute(
                        path: 'progress',
                        builder: (c, s) => ShnayimMikraProgressScreen(year: int.tryParse(s.uri.queryParameters['year'] ?? '')),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'tehillim',
                    builder: (c, s) => const TehillimScreen(),
                    routes: [
                      GoRoute(
                        path: 'read',
                        builder: (c, s) {
                          final q = s.uri.queryParameters;
                          return TehillimReaderScreen(
                            key: ValueKey(s.uri.toString()),
                            portion: Portion(q['en'] ?? 'Tehillim', q['he'] ?? 'תהלים', Portion.decode(q['p'] ?? '1')),
                          );
                        },
                      ),
                    ],
                  ),
                  // Opened from the Torah tab, so it doesn't add a tab to the bar.
                  GoRoute(path: 'shiurim', builder: (c, s) => const ShiurimScreen()),
                  // The study reader: any unit of the Gemara, Mishnah or Kitzur.
                  GoRoute(path: 'read', builder: (c, s) {
                    final q = s.uri.queryParameters;
                    return GemaraReaderScreen(
                      key: ValueKey(s.uri.toString()),
                      tractate: q['b'] ?? q['t'] ?? 'Berakhot',
                      amud: q['u'] ?? q['a'] ?? '2a',
                      segment: int.tryParse(q['s'] ?? ''),
                      from: int.tryParse(q['from'] ?? ''),
                      to: int.tryParse(q['to'] ?? ''),
                    );
                  }),
                  GoRoute(
                    path: 'gemara',
                    builder: (c, s) => const StudyHomeScreen(kind: StudyKind.bavli),
                    routes: [
                      // Older links to the Gemara reader.
                      GoRoute(path: 'read', builder: (c, s) {
                    final q = s.uri.queryParameters;
                    return GemaraReaderScreen(
                      key: ValueKey(s.uri.toString()),
                      tractate: q['b'] ?? q['t'] ?? 'Berakhot',
                      amud: q['u'] ?? q['a'] ?? '2a',
                      segment: int.tryParse(q['s'] ?? ''),
                      from: int.tryParse(q['from'] ?? ''),
                      to: int.tryParse(q['to'] ?? ''),
                    );
                  }),
                      GoRoute(path: ':tractate', builder: (c, s) => StudyBookScreen(book: s.pathParameters['tractate']!)),
                    ],
                  ),
                  GoRoute(
                    path: 'mishnah',
                    builder: (c, s) => const StudyHomeScreen(kind: StudyKind.mishnah),
                    routes: [
                      GoRoute(path: ':book', builder: (c, s) => StudyBookScreen(book: s.pathParameters['book']!)),
                    ],
                  ),
                  GoRoute(
                    path: ':category',
                    builder: (c, s) => TorahCategoryScreen(category: s.pathParameters['category']!),
                    routes: [
                      GoRoute(
                        path: ':work',
                        builder: (c, s) => TorahWorkScreen(category: s.pathParameters['category']!, work: s.pathParameters['work']!),
                        routes: [
                          GoRoute(
                            path: 'read',
                            builder: (c, s) {
                              final q = s.uri.queryParameters;
                              // The Kitzur reads in the study reader (views, marks,
                              // reader mode); its daily portion is 1-based here.
                              // A single se'if (a search hit, a spoken
                              // reference) opens at it rather than as a day's
                              // portion.
                              if (s.pathParameters['work'] == 'kitzur') {
                                final from = int.tryParse(q['from'] ?? '');
                                final to = int.tryParse(q['to'] ?? '');
                                final one = from != null && from == to;
                                return GemaraReaderScreen(
                                  key: ValueKey(s.uri.toString()),
                                  tractate: kitzurId,
                                  amud: q['siman'] ?? '1',
                                  segment: one ? from - 1 : null,
                                  from: from == null || one ? null : from - 1,
                                  to: to == null || one ? null : to - 1,
                                );
                              }
                              return TorahReaderScreen(
                                key: ValueKey(s.uri.toString()),
                                category: s.pathParameters['category']!,
                                work: s.pathParameters['work']!,
                                siman: int.tryParse(q['siman'] ?? '') ?? 1,
                                from: int.tryParse(q['from'] ?? ''),
                                to: int.tryParse(q['to'] ?? ''),
                              );
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ]),
            StatefulShellBranch(observers: _sheetObservers(), routes: [GoRoute(path: '/shiurim', builder: (c, s) => const ShiurimScreen())]),
            StatefulShellBranch(observers: _sheetObservers(), routes: [
              GoRoute(
                path: '/settings',
                builder: (c, s) => const SettingsScreen(),
                routes: [
                  GoRoute(path: 'location', parentNavigatorKey: _rootKey, builder: (c, s) => const LocationScreen()),
                  GoRoute(path: 'fonts', parentNavigatorKey: _rootKey, builder: (c, s) => const FontGalleryScreen()),
                  GoRoute(path: 'offline', parentNavigatorKey: _rootKey, builder: (c, s) => const OfflineScreen()),
                  GoRoute(path: 'sync', parentNavigatorKey: _rootKey, builder: (c, s) => const SyncScreen()),
                  GoRoute(path: 'integrations', parentNavigatorKey: _rootKey, builder: (c, s) => const IntegrationsScreen()),
                  GoRoute(path: 'cards', parentNavigatorKey: _rootKey, builder: (c, s) => const CardGalleryScreen()),
                  GoRoute(path: 'rules', parentNavigatorKey: _rootKey, builder: (c, s) => const CustomRulesScreen()),
                  GoRoute(path: 'tabs', parentNavigatorKey: _rootKey, builder: (c, s) => const NavTabsScreen()),
                ],
              ),
            ]),
          ],
        ),
        // Home shortcuts open prayers above the tabs, so back returns Home.
        // The Siddur tab then opens on its first screen, not on a prayer
        // left open there before.
        GoRoute(path: '/pray/:section', parentNavigatorKey: _rootKey, builder: (c, s) {
          AdaptiveShell.siddurStale = true;
          return SectionReaderScreen(section: s.pathParameters['section']!);
        }),
        GoRoute(
          path: '/read/:book',
          parentNavigatorKey: _rootKey,
          builder: (c, s) {
            AdaptiveShell.siddurStale = true;
            return ReaderScreen(book: s.pathParameters['book']!, nodeId: s.uri.queryParameters['node'] ?? '', standalone: true);
          },
        ),
        GoRoute(
          path: '/ask',
          parentNavigatorKey: _rootKey,
          builder: (c, s) => AskScreen(topic: s.uri.queryParameters['topic'], query: s.uri.queryParameters['q']),
        ),
        GoRoute(path: '/update', parentNavigatorKey: _rootKey, builder: (c, s) => const UpdateScreen()),
        GoRoute(path: '/setup', parentNavigatorKey: _rootKey, builder: (c, s) => const SetupScreen()),
        GoRoute(path: '/shared-note', parentNavigatorKey: _rootKey, builder: (c, s) => const SharedNoteScreen()),
        GoRoute(path: '/personal-dates', parentNavigatorKey: _rootKey, builder: (c, s) => const PersonalDatesScreen()),
        GoRoute(path: '/alerts', parentNavigatorKey: _rootKey, builder: (c, s) => const AlertsScreen()),
        GoRoute(path: '/calendar', parentNavigatorKey: _rootKey, builder: (c, s) => const CalendarScreen()),
        GoRoute(path: '/learning', parentNavigatorKey: _rootKey, builder: (c, s) => const LearningScreen()),
        GoRoute(path: '/meein-shalosh', parentNavigatorKey: _rootKey, builder: (c, s) => const MeeinShaloshScreen()),
        GoRoute(
            path: '/daf-video',
            parentNavigatorKey: _rootKey,
            builder: (c, s) => DafVideoScreen(
                key: ValueKey(s.uri.toString()),
                tractate: s.uri.queryParameters['t'] ?? 'Berakhot',
                unit: s.uri.queryParameters['d'] ?? '2')),
      ],
    ));

class SiddurApp extends ConsumerWidget {
  const SiddurApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final wallpaper = s.palette == AppPalette.wallpaper ? ref.watch(wallpaperColorProvider).value : null;
    shabbatName = s.ashkenaziSpelling ? 'Shabbos' : 'Shabbat';
    dateLocale = s.uiLanguage == UiLanguage.en ? 'en' : 'he';
    return MaterialApp.router(
      title: 'Amud',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(s, Brightness.light, wallpaper: wallpaper),
      darkTheme: buildTheme(s, Brightness.dark, wallpaper: wallpaper),
      themeMode: s.flutterThemeMode,
      routerConfig: ref.watch(routerProvider),
      locale: s.uiLanguage.locale,
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: [for (final l in UiLanguage.values) l.locale],
      builder: (context, child) => AppText(
        lang: s.uiLanguage,
        ashkenazi: s.ashkenaziSpelling,
        child: ReaderDevice(child: LaunchAnimation(child: KeypadLayer(
          appMenu: (context) => _appMenu(context, ref),
          onBack: () => ref.read(routerProvider).routerDelegate.popRoute(),
          child: child!,
        ))),
      ),
    );
  }
}

/// The app's part of the left soft key's menu on a keypad phone: every
/// tab, then the shortcuts on the bar.
List<KeypadMenuItem> _appMenu(BuildContext context, WidgetRef ref) {
  final router = ref.read(routerProvider);
  final ids = [for (final t in navTabs) t.$1, ...ref.read(settingsProvider).navTabs.where(navShortcutIds.contains)];
  return [
    for (final id in ids)
      if (NavItem.of(id) case final item?)
        KeypadMenuItem(context.tr(item.label), icon: item.outlined, () {
          if (item.branch case final b?) {
            if (b == AdaptiveShell._siddurBranch) AdaptiveShell.siddurStale = false;
            router.go(_tabRoots.elementAt(b));
          } else {
            openFromOutside(router, item.route!);
          }
        }),
  ];
}

/// The first screen of each tab, in [navTabs] order.
const _tabRoots = {'/', '/siddur', '/zmanim', '/torah', '/shiurim', '/settings'};

/// Native navigation chrome: Cupertino tab bar on iOS/macOS, Material 3
/// navigation bar on phones, navigation rail on wide screens (tablet/web).
class AdaptiveShell extends ConsumerWidget {
  final StatefulNavigationShell shell;

  /// The current tab is on its first screen, so swiping moves between tabs.
  final bool atTabRoot;
  const AdaptiveShell({super.key, required this.shell, this.atTabRoot = false});

  /// The tabs and shortcuts on the bar, in the user's order (see
  /// [NavTabsScreen]). A hidden tab opened anyway (by a link, say) shows at
  /// the end while it's open, so the bar always marks where you are.
  /// Past what fits on this screen ([maxNavItems]) the last are left off.
  List<NavItem> _items(BuildContext context, List<String> ids, {required bool labels}) {
    final items = [for (final id in ids) ?NavItem.of(id)];
    final all = items.any((t) => t.branch == shell.currentIndex) ? items : [...items, NavItem.of(navTabs[shell.currentIndex].$1)!];
    return fitNavItems(all, maxNavItems(context, labels: labels, ids: [for (final t in all) t.id]), branch: shell.currentIndex);
  }

  /// A prayer was opened above the tabs (from Home, a link), so the
  /// Siddur tab goes back to its first screen when next opened.
  static var siddurStale = false;
  static final _siddurBranch = _tabRoots.toList().indexOf('/siddur');

  void _go(int branch) {
    final stale = branch == _siddurBranch && siddurStale;
    if (branch == _siddurBranch) siddurStale = false;
    shell.goBranch(branch, initialLocation: branch == shell.currentIndex || stale);
  }

  /// Opens [item]: its tab, or a shortcut's page the way a link would.
  void _open(BuildContext context, NavItem item) {
    if (item.branch case final b?) return _go(b);
    analytics.event('nav_shortcut', {'to': item.id});
    openFromOutside(GoRouter.of(context), item.route!);
  }

  /// The tabs on either side, for [TabSwipe]; none while focus mode hides
  /// the navigation, and none from Home, which a stray swipe shouldn't
  /// leave. Shortcuts are passed over: they open a page, not a tab.
  Widget _swipeable(bool focus, List<NavItem> items) {
    final tabs = [for (final t in items) ?t.branch];
    final i = tabs.indexOf(shell.currentIndex);
    final home = shell.currentIndex == _tabRoots.toList().indexOf('/');
    VoidCallback? to(int j) => !atTabRoot || focus || home || j < 0 || j >= tabs.length
        ? null
        : () {
            analytics.event('tab_swipe', {'to': navTabs[tabs[j]].$1});
            _go(tabs[j]);
          };
    return TabSwipe(onNext: to(i + 1), onPrevious: to(i - 1), child: shell);
  }

  /// A keypad phone: no tab bar (its icons don't fit the screen, and the
  /// left soft key lists the tabs). At a tab's first screen left and right
  /// move between tabs, and back goes Home rather than out of the app.
  Widget _keypad(BuildContext context, WidgetRef ref) {
    final tabs = [for (final id in ref.watch(settingsProvider.select((s) => s.navTabs))) ?NavItem.of(id)?.branch];
    final i = tabs.indexOf(shell.currentIndex);
    final home = _tabRoots.toList().indexOf('/');
    return PopScope(
      canPop: !atTabRoot || shell.currentIndex == home,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _go(home);
      },
      child: Scaffold(
        body: Actions(
          actions: {
            DirectionalFocusIntent: DirectionalOrScrollAction(
              onEdge: (d) {
                if (!atTabRoot || i < 0) return false;
                final forward = (d == TraversalDirection.right) == (Directionality.of(context) == TextDirection.ltr);
                final j = forward ? i + 1 : i - 1;
                if (j < 0 || j >= tabs.length) return false;
                _go(tabs[j]);
                return true;
              },
            ),
          },
          child: shell,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(keypadModeProvider)) return _keypad(context, ref);
    final wide = MediaQuery.sizeOf(context).width >= navRailWidth;
    final labels = ref.watch(settingsProvider.select((s) => s.navLabels));
    final items = _items(context, ref.watch(settingsProvider.select((s) => s.navTabs)), labels: labels);
    final selected = items.indexWhere((t) => t.branch == shell.currentIndex);
    void onTap(int i) => _open(context, items[i]);
    // Reader focus mode slides the navigation out of view.
    final focus = ref.watch(focusModeProvider);
    Widget away(Widget bar, {required bool vertical}) => ClipRect(
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeInOutCubic,
            alignment: vertical ? Alignment.topCenter : AlignmentDirectional.centerEnd,
            heightFactor: vertical && focus ? 0 : 1,
            widthFactor: !vertical && focus ? 0 : 1,
            child: bar,
          ),
        );
    // Without labels, the label still names the item to screen readers and
    // in a tooltip.
    Widget icon(IconData i, NavItem t) => labels ? Icon(i) : Tooltip(message: context.tr(t.label), child: Icon(i));
    if (wide) {
      return Scaffold(
        body: Row(children: [
          away(
            vertical: false,
            Row(children: [
              NavigationRail(
                selectedIndex: selected,
                onDestinationSelected: onTap,
                labelType: labels ? NavigationRailLabelType.all : NavigationRailLabelType.none,
                destinations: [
                  for (final t in items)
                    NavigationRailDestination(icon: icon(t.outlined, t), selectedIcon: icon(t.selected, t), label: Text(context.tr(t.label))),
                ],
              ),
              const VerticalDivider(width: 1),
            ]),
          ),
          Expanded(child: _swipeable(focus, items)),
        ]),
      );
    }
    if (isLiquidGlass) {
      // Pages scroll under the floating bar, so its glass has something to
      // refract. Their scroll views leave room at the end (pagePadding).
      return Scaffold(
        extendBody: true,
        body: _swipeable(focus, items),
        bottomNavigationBar: away(vertical: true, _GlassTabBar(items: items, selected: selected, labels: labels, onTap: onTap)),
      );
    }
    if (isCupertinoPlatform) {
      return Scaffold(
        body: _swipeable(focus, items),
        bottomNavigationBar: away(vertical: true, CupertinoTabBar(
          currentIndex: selected,
          onTap: onTap,
          activeColor: Theme.of(context).colorScheme.primary,
          items: [
            for (final t in items) BottomNavigationBarItem(icon: icon(t.cupertino, t), label: labels ? context.tr(t.label) : null),
          ],
        )),
      );
    }
    return Scaffold(
      body: _swipeable(focus, items),
      bottomNavigationBar: away(
        vertical: true,
        NavigationBar(
          selectedIndex: selected,
          onDestinationSelected: onTap,
          labelBehavior: labels ? NavigationDestinationLabelBehavior.alwaysShow : NavigationDestinationLabelBehavior.alwaysHide,
          height: labels ? null : 64,
          destinations: [
            for (final t in items) NavigationDestination(icon: Icon(t.outlined), selectedIcon: Icon(t.selected), label: context.tr(t.label)),
          ],
        ),
      ),
    );
  }
}

/// One per navigator: counts the sheets and dialogs open over the glass tab
/// bar (iOS 26), which UIKit would otherwise draw on top of them. Most
/// sheets open on their tab's navigator, under the bar.
List<NavigatorObserver> _sheetObservers() => [if (isLiquidGlass) _SheetObserver()];

class _SheetObserver extends NavigatorObserver {
  static final open = ValueNotifier(0);

  static bool _covers(Route<dynamic> r) => r is ModalBottomSheetRoute || r is RawDialogRoute || r is CupertinoModalPopupRoute;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_covers(route)) open.value++;
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _gone(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) => _gone(route);

  void _gone(Route<dynamic> route) {
    if (_covers(route) && open.value > 0) open.value--;
  }
}

/// UIKit's own tab bar, in Liquid Glass (iOS 26).
class _GlassTabBar extends StatefulWidget {
  final List<NavItem> items;
  final int selected;
  final bool labels;
  final ValueChanged<int> onTap;
  const _GlassTabBar({required this.items, required this.selected, required this.labels, required this.onTap});

  @override
  State<_GlassTabBar> createState() => _GlassTabBarState();
}

class _GlassTabBarState extends State<_GlassTabBar> {
  void _tap(int i) {
    widget.onTap(i);
    // UIKit has already marked the tapped item. A shortcut opens a page and
    // leaves the tab where it was, so the bar is rebuilt to mark it again.
    if (widget.items[i].branch == null) setState(() {});
  }

  // UIKit's own tab bar size; the package's default (24pt) is larger.
  static const _iconSize = 18.0;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: _SheetObserver.open,
        // While a sheet or dialog is up the bar steps aside, as UIKit's does
        // under a sheet.
        builder: (context, sheets, bar) => sheets > 0 ? const SizedBox.shrink() : bar!,
        // The bar reports its own height, home indicator included.
        child: CNTabBar(
          currentIndex: widget.selected,
          onTap: _tap,
          tint: Theme.of(context).colorScheme.primary,
          iconSize: _iconSize,
          items: [
            for (final t in widget.items)
              CNTabBarItem(
                label: widget.labels ? context.tr(t.label) : null,
                icon: CNSymbol(t.symbols.$1, size: _iconSize),
                activeIcon: CNSymbol(t.symbols.$2, size: _iconSize),
              ),
          ],
        ),
      );
}
