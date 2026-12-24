import 'dart:ui' show ImageFilter;

import 'package:cupertino_native_better/cupertino_native_better.dart' show CNGlassEffectShape, LiquidGlassConfig, LiquidGlassContainer;
import 'package:flutter/material.dart';

import 'theme.dart';

export 'theme.dart' show isLiquidGlass;

/// A page's bar. On iOS 26 it's Liquid Glass, as Apple's guidelines put the
/// navigation layer: it floats over the page, which scrolls under it and
/// shows through, blurred, fading out toward the bar's lower edge (the
/// scroll edge effect), and its buttons sit together in one capsule. The
/// page's Scaffold sets `extendBodyBehindAppBar: isLiquidGlass` and pads its
/// scroll view with `pagePadding`, so the page starts below the bar.
/// Anywhere else it's an ordinary [AppBar].
class GlassAppBar extends AppBar {
  GlassAppBar({
    super.key,
    super.leading,
    super.automaticallyImplyLeading,
    Widget? title,
    List<Widget>? actions,
    super.bottom,
    Color? backgroundColor,
    super.foregroundColor,
    super.primary,
    bool? centerTitle,
    double? titleSpacing,
    double? toolbarHeight,
    // Off in a [ReaderFrame], whose glass is behind the bar and the strips
    // below it together.
    bool backdrop = true,
    // A tab's own first page, whose title is large, as Apple and Material
    // both set it, so it says where you are.
    bool large = false,
  }) : super(
          title: large && title != null ? _LargeTitle(child: title) : title,
          centerTitle: large ? false : centerTitle,
          titleSpacing: large ? 20 : titleSpacing,
          toolbarHeight: large ? 64 : toolbarHeight,
          actions: isLiquidGlass && actions != null && actions.isNotEmpty
              ? [GlassCapsule(children: actions), const SizedBox(width: 8)]
              : actions,
          backgroundColor: isLiquidGlass ? Colors.transparent : backgroundColor,
          flexibleSpace: isLiquidGlass && backdrop ? const GlassBackdrop() : null,
          scrolledUnderElevation: isLiquidGlass ? 0 : null,
          surfaceTintColor: isLiquidGlass ? Colors.transparent : null,
          elevation: isLiquidGlass ? 0 : null,
        );
}

class _LargeTitle extends StatelessWidget {
  final Widget child;
  const _LargeTitle({required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DefaultTextStyle.merge(
      style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700, color: theme.colorScheme.onSurface),
      // With a line under it (Zmanim's place) and large text, it shrinks to
      // the bar rather than running off it.
      // (An app bar measures its title without a height limit, so the limit
      // is set here.)
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 56),
        child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: child),
      ),
    );
  }
}

/// The glass behind a bar: what scrolls under it, blurred, in the page's
/// colour, fading out toward the content.
class GlassBackdrop extends StatelessWidget {
  /// How much of the page's colour is left at the lower edge: a taller
  /// sheet of glass, with text on it near that edge, keeps more.
  final double fadeTo;

  /// The page's colour, unless what's under the bar has its own (Home's sky).
  final Color? color;
  const GlassBackdrop({super.key, this.fadeTo = 0.35, this.color});

  @override
  Widget build(BuildContext context) {
    final surface = color ?? Theme.of(context).colorScheme.surface;
    // Reduce Transparency, or increased contrast: a solid bar.
    final solid = MediaQuery.highContrastOf(context);
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: solid
                  ? [surface, surface]
                  : [surface.withValues(alpha: 0.88), surface.withValues(alpha: 0.72), surface.withValues(alpha: fadeTo)],
              stops: solid ? null : const [0, 0.7, 1],
            ),
          ),
          // Fills the bar: alone, a decoration takes no room.
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

/// A bar's buttons together on one piece of glass, as iOS 26 groups them.
class GlassCapsule extends StatelessWidget {
  final List<Widget> children;
  const GlassCapsule({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    if (useNativeControls) {
      return Center(
        child: LiquidGlassContainer(
          config: const LiquidGlassConfig(shape: CNGlassEffectShape.capsule, interactive: true),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: IconTheme.merge(
              data: IconThemeData(color: theme.colorScheme.onSurface),
              child: Row(mainAxisSize: MainAxisSize.min, children: children),
            ),
          ),
        ),
      );
    }
    return Center(
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: StadiumBorder(side: BorderSide(color: (dark ? Colors.white : Colors.black).withValues(alpha: dark ? 0.14 : 0.07))),
          color: dark ? Colors.white.withValues(alpha: 0.08) : Colors.white.withValues(alpha: 0.55),
          shadows: [BoxShadow(color: Colors.black.withValues(alpha: dark ? 0.3 : 0.06), blurRadius: 12, offset: const Offset(0, 2))],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          // Monochrome, as Apple's bars are: the content keeps the colour.
          child: IconTheme.merge(
            data: IconThemeData(color: theme.colorScheme.onSurface),
            child: Row(mainAxisSize: MainAxisSize.min, children: children),
          ),
        ),
      ),
    );
  }
}

/// A strip under a bar (a reader's jump bar, its date): no colour of its
/// own on the glass behind a reader's bars ([GlassBars], iOS 26); [color]
/// anywhere else.
Color glassStrip(BuildContext context, Color color) =>
    context.dependOnInheritedWidgetOfExactType<GlassBars>() != null ? Colors.transparent : color;

/// Marks the bars on a reader's glass (ReaderFrame), for [glassStrip].
class GlassBars extends InheritedWidget {
  const GlassBars({super.key, required super.child});

  @override
  bool updateShouldNotify(GlassBars oldWidget) => false;
}
