import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import 'native.dart';

/// An item of [GlassTabBar]: its icon when the tab isn't open and when it is.
typedef GlassTab = ({Widget icon, Widget selectedIcon, String label});

/// The floating tab bar of iOS 26, drawn by Flutter. UIKit's own, embedded,
/// was put together with the page again on every frame, and made anew each
/// time a sheet closed.
class GlassTabBar extends StatelessWidget {
  final List<GlassTab> items;

  /// -1 when none is open.
  final int selected;
  final bool labels;
  final ValueChanged<int> onTap;
  const GlassTabBar({super.key, required this.items, required this.selected, required this.labels, required this.onTap});

  static const _height = 62.0, _inset = 4.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final solid = MediaQuery.highContrastOf(context);
    // As far from the bottom as from the sides, over the home indicator.
    final below = math.max(8.0, MediaQuery.paddingOf(context).bottom - 13);
    final body = DecoratedBox(
      decoration: ShapeDecoration(
        color: (dark ? scheme.surfaceContainerHigh : scheme.surface).withValues(alpha: solid ? 1 : 0.78),
        shape: StadiumBorder(side: BorderSide(color: (dark ? Colors.white : Colors.black).withValues(alpha: dark ? 0.16 : 0.08), width: 0.7)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(_inset),
        child: Stack(children: [
          if (selected >= 0)
            Positioned.fill(
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutCubic,
                alignment: AlignmentDirectional(items.length < 2 ? 0 : selected * 2 / (items.length - 1) - 1, 0),
                child: FractionallySizedBox(
                  widthFactor: 1 / items.length,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: ShapeDecoration(shape: const StadiumBorder(), color: (dark ? Colors.white : Colors.black).withValues(alpha: dark ? 0.13 : 0.07)),
                  ),
                ),
              ),
            ),
          Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, t) in items.indexed) Expanded(child: _item(t, i == selected, scheme, () => onTap(i))),
          ]),
        ]),
      ),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, below),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: SizedBox(
            height: _height,
            child: RepaintBoundary(
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  shape: const StadiumBorder(),
                  shadows: [BoxShadow(color: Colors.black.withValues(alpha: dark ? 0.35 : 0.1), blurRadius: 16, offset: const Offset(0, 3), blurStyle: BlurStyle.outer)],
                ),
                child: solid
                    ? body
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(_height / 2),
                        child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16), child: body),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _item(GlassTab t, bool on, ColorScheme scheme, VoidCallback open) {
    final color = on ? scheme.primary : scheme.onSurface;
    return GlassPress(
      onPressed: open,
      label: t.label,
      selected: on,
      child: IconTheme.merge(
        data: IconThemeData(color: color, size: 25),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          // One size at every text size, as UIKit's is; a long name shrinks.
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            on ? t.selectedIcon : t.icon,
            if (labels)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(t.label,
                      maxLines: 1,
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(fontSize: 10.5, height: 1.2, color: color, fontWeight: on ? FontWeight.w700 : FontWeight.w600)),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

/// Three books on a shelf, which neither icon font has as iOS draws them.
class BooksIcon extends StatelessWidget {
  final bool filled;
  const BooksIcon({super.key, this.filled = false});

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    return CustomPaint(size: Size.square(theme.size ?? 24), painter: _BooksPainter(theme.color ?? Colors.black, filled));
  }
}

class _BooksPainter extends CustomPainter {
  final Color color;
  final bool filled;
  const _BooksPainter(this.color, this.filled);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.7
      ..style = filled ? PaintingStyle.fill : PaintingStyle.stroke;
    void book(double x, double top) => canvas.drawRRect(
        RRect.fromLTRBR(x, top, x + (filled ? 5.4 : 4.4), 20.5, const Radius.circular(1.2)), p);
    book(3, 4);
    book(9, 6.5);
    canvas
      ..save()
      ..translate(15.2, 5.6)
      ..rotate(-0.2);
    canvas.drawRRect(RRect.fromLTRBR(0, 0, filled ? 5 : 4.2, 15.2, const Radius.circular(1.2)), p);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BooksPainter old) => old.color != color || old.filled != filled;
}
