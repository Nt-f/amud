import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n.dart';
import '../../core/search.dart';
import '../search/search_sources.dart';
import '../../core/adaptive.dart';
import '../../core/focus_mode.dart';
import '../../core/glass.dart';
import '../setup/whats_new.dart';
import '../update/update_screen.dart';
import 'card_registry.dart';
import 'cards/card_frame.dart';
import 'cards/day_sky_card.dart';
import 'today.dart';
import '../../core/native.dart';

final _editingProvider = StateProvider<bool>((ref) => false);

/// A dashboard of configurable cards. When the date comes first, as it does
/// unless the user moves it, the page opens on the sky of this hour, which
/// runs behind the search bar and the status bar; the cards scroll under
/// both.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  /// The heights of what floats over the page and of the sky's own row.
  double _header = 0;
  double _sky = 0;
  double _offset = 0;

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    final was = (_offset > 4, _offset > _sky);
    _offset = n.metrics.pixels;
    if (was != (_offset > 4, _offset > _sky)) setState(() {});
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final editing = ref.watch(_editingProvider);
    final cards = ref.watch(dashboardProvider);
    final registry = ref.watch(cardRegistryProvider);
    final theme = Theme.of(context);
    final query = SearchQuery(ref.watch(pageSearchProvider('home')));
    final grid = editing || query.isEmpty;
    final first = cards.where((c) => registry[c.type]?.visible?.call(ref, c) ?? true).firstOrNull;
    final sky = !editing && query.isEmpty && first?.type == 'hebrewDate';
    // The bars are over the sky until it has scrolled away under them.
    // UIKit's field can't change colour while it's typed in, so what it was
    // typed over stays behind it until the search is over.
    final typing = useNativeControls && !editing && !query.isEmpty && first?.type == 'hebrewDate';
    final overSky = (sky || typing) && _offset <= _sky;
    final behind = overSky ? ref.watch(homeSkyProvider).ground(dim: theme.brightness == Brightness.dark).$1 : theme.colorScheme.surface;
    final light = overSky || theme.brightness == Brightness.dark;

    // No app bar: the date card already shows the date, and the space goes
    // to the cards. Editing is at the bottom of the dashboard.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: light ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        floatingActionButton: editing
            ? NativeFab(
                onPressed: () => ref.read(_editingProvider.notifier).state = false,
                icon: Icons.check,
                label: context.tr('Done'),
              )
            : null,
        body: Stack(children: [
          Positioned.fill(
            child: grid
                ? NotificationListener<ScrollNotification>(
                    onNotification: _onScroll,
                    child: _Grid(
                      cards: cards,
                      registry: registry,
                      editing: editing,
                      top: _header,
                      sky: sky,
                      onSkyHeight: (h) => setState(() => _sky = h),
                    ),
                  )
                : SingleChildScrollView(
                    padding: pagePadding(context, EdgeInsets.only(top: _header, bottom: 24)),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 720),
                        child: GlobalSearchResults(query: query),
                      ),
                    ),
                  ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: MeasureHeight(
              onHeight: (h) {
                if (mounted && h != _header) setState(() => _header = h);
              },
              child: Stack(children: [
                // Clear at the top of the sky; once cards scroll under the
                // bars, glass (iOS 26) or the page's own colour.
                Positioned.fill(
                  child: IgnorePointer(
                    child: AnimatedOpacity(
                      opacity: sky && _offset <= 4 ? 0 : 1,
                      duration: const Duration(milliseconds: 180),
                      child: isLiquidGlass
                          ? GlassBackdrop(color: behind, fadeTo: 0.5)
                          : AnimatedContainer(duration: const Duration(milliseconds: 180), color: behind),
                    ),
                  ),
                ),
                SafeArea(
                  bottom: false,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    // Several new features at once make a tall banner: it
                    // scrolls within at most half the screen rather than
                    // pushing Home off it.
                    ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.5),
                      child: const SingleChildScrollView(child: Column(children: [UpdateBanner(), WhatsNewBanner()])),
                    ),
                    // Searches everything: prayers, zmanim, Torah, pages, settings.
                    if (!editing)
                      Center(
                        heightFactor: 1,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 720),
                          child: PageSearchBar(page: 'home', hint: context.tr('Search prayers, zmanim, Torah…'), onSky: overSky),
                        ),
                      ),
                  ]),
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

class _Grid extends ConsumerWidget {
  final List<CardConfig> cards;
  final CardRegistry registry;

  /// Editing shows the same cards, hidden ones too, each with its
  /// controls under it; tapping one opens its settings with a live preview.
  final bool editing;

  /// Room for the bars floating over the page's top.
  final double top;

  /// The date, first, opens the page on the sky ([SkyBleed]).
  final bool sky;
  final ValueChanged<double> onSkyHeight;
  const _Grid({required this.cards, required this.registry, this.editing = false, required this.top, required this.sky, required this.onSkyHeight});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return LayoutBuilder(builder: (context, c) {
      const gap = 12.0;
      final width = c.maxWidth;
      // 2 columns on phones, 4 on tablets, 6 on wide desktop/web; 1 on
      // phones too narrow for two compact cards side by side at this text
      // size (360dp Samsungs with larger text or Screen zoom), where times
      // and words broke mid-way.
      final scale = MediaQuery.textScalerOf(context).scale(1);
      final cols = width >= 1400 ? 6 : (width >= 840 ? 4 : ((width - 32 - gap) / 2 >= 150 * scale ? 2 : 1));
      final pad = width > 1400 ? (width - 1400) / 2 + 16 : 16.0;
      final colW = (width - pad * 2 - gap * (cols - 1)) / cols;
      double widthOf(int span) => colW * _spanOf(span, cols) + gap * (_spanOf(span, cols) - 1);
      return RefreshIndicator.adaptive(
        edgeOffset: top,
        onRefresh: () async => ref.invalidate(todaySnapshotProvider),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: pagePadding(context, EdgeInsets.fromLTRB(pad, top + (sky ? 0 : 12), pad, editing ? 96 : 24)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (editing)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                child: Text(context.tr('Edit dashboard'), style: Theme.of(context).textTheme.titleLarge),
              ),
            for (final (i, row) in _rows(ref, cols).indexed)
              Padding(
                padding: EdgeInsets.only(top: i == 0 ? 0 : gap),
                child: _skyRow(i == 0 && sky, _EqualHeightRow(gap: gap, children: [
                  for (final (j, card) in row.indexed)
                    SizedBox(
                      width: widthOf(card.span),
                      child: editing
                          ? _EditableCard(card: card, cards: cards, registry: registry, cols: cols, widthOf: widthOf)
                          : i == 0 && j == 0 && sky
                              ? SkyBleed(width: width, side: pad, child: _buildCard(context, ref, card))
                              : _buildCard(context, ref, card),
                    ),
                ])),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Center(
                child: editing
                    ? Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
                        NativeButton.tonalIcon(
                          onPressed: () => _addCard(context, ref, widthOf),
                          icon: const Icon(Icons.add),
                          label: Text(context.tr('Add card')),
                        ),
                        NativeButton.textIcon(
                          onPressed: () async {
                            if (await showAdaptiveConfirm(context,
                                title: context.tr('Reset dashboard?'), message: context.tr('Restore the default cards.'))) {
                              ref.read(dashboardProvider.notifier).reset();
                            }
                          },
                          icon: const Icon(Icons.restart_alt),
                          label: Text(context.tr('Reset layout')),
                        ),
                      ])
                    : NativeButton.textIcon(
                        onPressed: () => ref.read(_editingProvider.notifier).state = true,
                        icon: const Icon(Icons.dashboard_customize_outlined),
                        label: Text(context.tr('Edit dashboard')),
                      ),
              ),
            ),
          ]),
        ),
      );
    });
  }

  /// The row on the sky reports its height, so the bars above know when it
  /// has scrolled away.
  Widget _skyRow(bool sky, Widget row) => sky ? MeasureHeight(onHeight: onSkyHeight, child: row) : row;

  /// Cards packed into rows of at most [cols] columns, in order: the
  /// visible ones, or all of them while editing.
  List<List<CardConfig>> _rows(WidgetRef ref, int cols) {
    final rows = <List<CardConfig>>[];
    var used = cols;
    for (final card in cards) {
      if (!editing && !(registry[card.type]?.visible?.call(ref, card) ?? true)) continue;
      final span = _spanOf(card.span, cols);
      if (used + span > cols) {
        rows.add([]);
        used = 0;
      }
      rows.last.add(card);
      used += span;
    }
    return rows;
  }

  Widget _buildCard(BuildContext context, WidgetRef ref, CardConfig card) => _cardOf(context, ref, registry, card);

  Future<void> _addCard(BuildContext context, WidgetRef ref, double Function(int span) widthOf) async {
    final t = await showNativeSheet<CardType>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.8),
          child: ListView(shrinkWrap: true, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(context.tr('Add a card'), style: Theme.of(ctx).textTheme.titleLarge),
            ),
            for (final t in registry.all)
              ListTile(
                leading: CircleAvatar(child: Icon(t.icon)),
                title: Text(context.tr(t.title)),
                subtitle: _ShownWhen(
                    text: context.tr(t.description),
                    when: t.shownWhen?.call(CardConfig(id: '', type: t.type, settings: t.defaults))),
                onTap: () => Navigator.pop(ctx, t),
              ),
          ]),
        ),
      ),
    );
    if (t == null) return;
    final card = CardConfig(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      type: t.type,
      span: t.defaultSpan,
      settings: Map.of(t.defaults),
    );
    ref.read(dashboardProvider.notifier).add(card);
    // Straight to its settings, so a new card is set up while looking at it.
    if (t.editor != null && context.mounted) await _configure(context, ref, t, card, widthOf);
  }
}

int _spanOf(int span, int cols) => (span >= 2 ? (cols == 2 ? 2 : span.clamp(1, cols)) : 1);

Widget _cardOf(BuildContext context, WidgetRef ref, CardRegistry registry, CardConfig card) {
  final t = registry[card.type];
  if (t == null) return CardFrame(title: 'Unknown card', child: Text(card.type));
  return t.build(context, ref, card);
}

/// A card as it shows on the dashboard, with its controls under it. Its
/// own buttons don't work while editing; tapping it opens its settings.
class _EditableCard extends ConsumerWidget {
  final CardConfig card;
  final List<CardConfig> cards;
  final CardRegistry registry;
  final int cols;
  final double Function(int span) widthOf;
  const _EditableCard({required this.card, required this.cards, required this.registry, required this.cols, required this.widthOf});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(dashboardProvider.notifier);
    final theme = Theme.of(context);
    final t = registry[card.type];
    final i = cards.indexWhere((c) => c.id == card.id);
    final hidden = !(t?.visible?.call(ref, card) ?? true);
    final when = t?.shownWhen?.call(card);
    final configure = t == null ? null : () => _configure(context, ref, t, card, widthOf);
    // Reading order is left to right only with more than one column.
    final across = cols > 1;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outlineVariant, width: 1.5),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          GestureDetector(
            onTap: configure,
            child: Opacity(
              opacity: hidden ? 0.5 : 1,
              child: AbsorbPointer(child: _cardOf(context, ref, registry, card)),
            ),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (when != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
                child: _ShownWhen(when: when, hiddenNow: hidden),
              ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                NativeIconButton(
                  tooltip: context.tr('Move earlier'),
                  icon: Icon(across ? Icons.arrow_back : Icons.arrow_upward),
                  onPressed: i > 0 ? () => notifier.reorder(i, i - 1) : null,
                ),
                NativeIconButton(
                  tooltip: context.tr('Move later'),
                  icon: Icon(across ? Icons.arrow_forward : Icons.arrow_downward),
                  onPressed: i < cards.length - 1 ? () => notifier.reorder(i, i + 2) : null,
                ),
                if (configure != null)
                  NativeIconButton(tooltip: context.tr('Configure'), icon: const Icon(Icons.tune), onPressed: configure),
                NativeIconButton(
                  tooltip: context.tr('Remove'),
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => notifier.remove(card.id),
                ),
              ]),
            ),
          ]),
        ],
      ),
    );
  }
}

/// A card's settings, under a live preview of the card as they'd leave it,
/// at the width it would have on the dashboard.
Future<void> _configure(
    BuildContext context, WidgetRef ref, CardType t, CardConfig c, double Function(int span) widthOf) async {
  var draft = c;
  await showNativeSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.9),
            // The preview stays in view above the settings, and Save
            // below them; the settings scroll between.
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(context.tr('Configure {card}', {'card': context.tr(t.title)}), style: Theme.of(ctx).textTheme.titleLarge),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (ctx, box) => Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: ConstrainedBox(
                      // A tall card (the calendar) scrolls rather than
                      // pushing its settings off the sheet.
                      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.35),
                      child: SingleChildScrollView(
                        child: SizedBox(
                          width: widthOf(draft.span).clamp(0, box.maxWidth).toDouble(),
                          child: AbsorbPointer(child: t.build(ctx, ref, draft)),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      ChoiceBar<int>(
                        options: [
                          (1, context.tr('Compact'), Icons.grid_view),
                          (2, context.tr('Wide'), Icons.view_agenda_outlined),
                        ],
                        selected: draft.span >= 2 ? 2 : 1,
                        onChanged: (v) => setState(() => draft = draft.copyWith(span: v)),
                      ),
                      if (t.editor != null) ...[
                        const SizedBox(height: 12),
                        t.editor!(ctx, ref, draft, (v) => setState(() => draft = v)),
                      ],
                    ]),
                  ),
                ),
                const SizedBox(height: 12),
                NativeButton.filled(
                  onPressed: () {
                    ref.read(dashboardProvider.notifier).replace(draft);
                    Navigator.pop(ctx);
                  },
                  child: Text(context.tr('Save')),
                ),
              ]),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Lays its children out side by side, all as tall as the tallest, so
/// compact cards sharing a row line up. Children size their own width.
///
/// (IntrinsicHeight would do this too, but cards may use LayoutBuilder,
/// which can't report intrinsic sizes.)
class _EqualHeightRow extends MultiChildRenderObjectWidget {
  final double gap;
  const _EqualHeightRow({required this.gap, required super.children});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderEqualHeightRow(gap, Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, _RenderEqualHeightRow renderObject) => renderObject
    ..gap = gap
    ..textDirection = Directionality.of(context);
}

class _RowParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderEqualHeightRow extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _RowParentData>, RenderBoxContainerDefaultsMixin<RenderBox, _RowParentData> {
  _RenderEqualHeightRow(this._gap, this._textDirection);

  double _gap;
  set gap(double v) {
    if (v == _gap) return;
    _gap = v;
    markNeedsLayout();
  }

  TextDirection _textDirection;
  set textDirection(TextDirection v) {
    if (v == _textDirection) return;
    _textDirection = v;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _RowParentData) child.parentData = _RowParentData();
  }

  @override
  void performLayout() {
    final loose = BoxConstraints(maxWidth: constraints.maxWidth);
    var height = 0.0;
    for (var c = firstChild; c != null; c = childAfter(c)) {
      c.layout(loose, parentUsesSize: true);
      if (c.size.height > height) height = c.size.height;
    }
    final rtl = _textDirection == TextDirection.rtl;
    var x = 0.0;
    var tallest = height;
    for (var c = firstChild; c != null; c = childAfter(c)) {
      // At least the row's height, not exactly it: tight constraints would
      // make each card a relayout boundary, so a card whose content grows
      // later (data arriving) would overflow without the row hearing of it.
      c.layout(BoxConstraints(minWidth: c.size.width, maxWidth: c.size.width, minHeight: height), parentUsesSize: true);
      (c.parentData! as _RowParentData).offset = Offset(rtl ? constraints.maxWidth - x - c.size.width : x, 0);
      x += c.size.width + _gap;
      if (c.size.height > tallest) tallest = c.size.height;
    }
    size = constraints.constrain(Size(constraints.maxWidth, tallest));
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);
}

/// A card's description with, for a conditional card, when it shows (and
/// whether it is hidden right now), so a card missing from the dashboard
/// isn't a mystery.
class _ShownWhen extends StatelessWidget {
  final String? text;
  final String? when;
  final bool hiddenNow;
  const _ShownWhen({this.text, this.when, this.hiddenNow = false});

  @override
  Widget build(BuildContext context) {
    final w = when;
    if (w == null) return Text(text ?? '');
    final theme = Theme.of(context);
    final color = theme.colorScheme.tertiary;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (text != null) ...[Text(text!), const SizedBox(height: 2)],
      Row(children: [
        Icon(Icons.visibility_outlined, size: 14, color: color),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            hiddenNow ? '${context.tr(w)} · ${context.tr('hidden now')}' : context.tr(w),
            style: theme.textTheme.labelSmall?.copyWith(color: color),
          ),
        ),
      ]),
    ]);
  }
}
