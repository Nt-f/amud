import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/format.dart';
import '../../../core/l10n.dart';
import '../../../core/providers.dart';
import '../../../core/settings.dart';
import '../../zmanim/day_sky.dart';
import '../today.dart';

/// The sky over the user's place right now, for Home.
final homeSkyProvider = Provider<DaySky>((ref) {
  final t = ref.watch(todaySnapshotProvider);
  final opinion = ref.watch(settingsProvider.select((s) => s.opinion));
  final z = ref.watch(zmanimProvider(t.civil));
  return DaySky.at(t.now, alot: z.alotHaShachar(), rise: z.sunrise(), set: z.sunset(), tzeit: defaultTzeit(z, opinion));
});

/// Tells the date card it opens Home, so its sky runs to the screen's edges
/// and up behind the search bar and the status bar.
class SkyBleed extends InheritedWidget {
  /// The page's width, and the space between its edge and the cards.
  final double width;
  final double side;
  const SkyBleed({super.key, required this.width, required this.side, required super.child});

  /// How far the sky goes on under the card after it.
  static const below = 36.0;

  static SkyBleed? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<SkyBleed>();

  @override
  bool updateShouldNotify(SkyBleed old) => old.width != width || old.side != side;
}

/// The date set on the sky as it is at this hour. First on Home it has no
/// edges of its own ([SkyBleed]); anywhere else it's a card.
class DaySkyCard extends ConsumerWidget {
  final Widget child;
  const DaySkyCard({super.key, required this.child});

  /// The theme for what's written on the sky: white, whatever the page's.
  static ThemeData onSky(ThemeData theme) {
    final gold = AppPalette.amud.today.$2;
    return theme.copyWith(
      colorScheme: theme.colorScheme.copyWith(
        primary: Colors.white,
        onSurface: Colors.white,
        onSurfaceVariant: Colors.white.withValues(alpha: 0.88),
        surfaceContainerHighest: Colors.white.withValues(alpha: 0.16),
        outlineVariant: Colors.white.withValues(alpha: 0.4),
        tertiary: Color(gold),
      ),
      textTheme: theme.textTheme.apply(bodyColor: Colors.white, displayColor: Colors.white),
      iconTheme: theme.iconTheme.copyWith(color: Colors.white),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sky = ref.watch(homeSkyProvider);
    final theme = Theme.of(context);
    final bleed = SkyBleed.maybeOf(context);
    final (top, bottom) = sky.ground(dim: theme.brightness == Brightness.dark);
    final content = Theme(
      data: onSky(theme),
      child: DefaultTextStyle.merge(style: const TextStyle(color: Colors.white), child: Material(type: MaterialType.transparency, child: child)),
    );
    if (bleed == null) {
      return Card(
        clipBehavior: Clip.antiAlias,
        child: CustomPaint(
          painter: _GroundPainter(top, bottom, sky.night),
          child: Padding(padding: const EdgeInsets.all(18), child: content),
        ),
      );
    }
    return Stack(clipBehavior: Clip.none, children: [
      PositionedDirectional(
        start: -bleed.side,
        width: bleed.width,
        // Far above, for the bars and for pulling the page down.
        top: -_above,
        bottom: -SkyBleed.below,
        child: IgnorePointer(child: CustomPaint(painter: _GroundPainter(top, bottom, sky.night, above: _above))),
      ),
      Padding(padding: const EdgeInsets.fromLTRB(4, 8, 4, 16), child: content),
    ]);
  }

  static const _above = 900.0;
}

class _GroundPainter extends CustomPainter {
  final Color top;
  final Color bottom;
  final double night;

  /// How much of the top is plain sky, out of sight behind the bars.
  final double above;
  const _GroundPainter(this.top, this.bottom, this.night, {this.above = 0});

  // The same stars every night: placed once from a fixed seed.
  static final _stars = () {
    final r = math.Random(5787);
    return [for (var i = 0; i < 46; i++) (r.nextDouble(), r.nextDouble(), 0.5 + r.nextDouble() * 0.8, 0.25 + r.nextDouble() * 0.5)];
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [top, top, bottom], stops: [0, above / size.height, 1])
              .createShader(rect));
    if (night <= 0.3) return;
    // Behind the bars too: from a little above the card to its foot.
    final from = math.max(0.0, above - 130), h = size.height - from;
    for (final (x, y, r, a) in _stars) {
      canvas.drawCircle(Offset(x * size.width, from + y * h), r, Paint()..color = Colors.white.withValues(alpha: a * night));
    }
  }

  @override
  bool shouldRepaint(_GroundPainter old) => old.top != top || old.bottom != bottom || old.night != night || old.above != above;
}

/// The day from netz to shkiah as the sun's path over the horizon, with the
/// sun where it is now; after shkiah, the night to netz, with the moon.
class DayLine extends ConsumerWidget {
  const DayLine({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(todaySnapshotProvider);
    final hour12 = ref.watch(settingsProvider.select((s) => s.hour12));
    final z = ref.watch(zmanimProvider(t.civil));
    final rise = z.sunrise(), set = z.sunset();
    if (rise == null || set == null) return const SizedBox.shrink();
    final before = t.now.isBefore(rise), after = t.now.isAfter(set);
    final night = before || after;
    final from = before ? ref.watch(zmanimProvider(t.civil.addDays(-1))).sunset() : (after ? set : rise);
    final to = after ? ref.watch(zmanimProvider(t.civil.addDays(1))).sunrise() : (before ? rise : set);
    if (from == null || to == null) return const SizedBox.shrink();
    final at = (t.now.difference(from).inSeconds / to.difference(from).inSeconds).clamp(0.0, 1.0);
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    Widget end(String name, DateTime time) => Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('${context.tr(name)} ${keepTogether(formatTime(time, t.location, hour12: hour12))}', style: style),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ExcludeSemantics(
        child: SizedBox(
          height: 52,
          child: CustomPaint(painter: _DayLinePainter(at, night: night, rtl: Directionality.of(context) == TextDirection.rtl)),
        ),
      ),
      const SizedBox(height: 2),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, spacing: 12, children: [
        end(night ? 'Shkiah' : 'Netz', from),
        end(night ? 'Netz' : 'Shkiah', to),
      ]),
    ]);
  }
}

class _DayLinePainter extends CustomPainter {
  final double at;
  final bool night;
  final bool rtl;
  const _DayLinePainter(this.at, {required this.night, required this.rtl});

  @override
  void paint(Canvas canvas, Size size) {
    const r = 7.0, glow = 5.0;
    // A shallow arc between the two ends of the horizon, the sun's glow
    // staying inside the box all along it.
    final ground = size.height - r - glow;
    final path = Path()
      ..moveTo(r, ground)
      ..quadraticBezierTo(size.width / 2, 2 * (r + glow) - ground, size.width - r, ground);
    final x = r + (rtl ? 1 - at : at) * (size.width - 2 * r);
    // The point of the arc over [x]: along it, x goes evenly with t.
    final t = (x - r) / (size.width - 2 * r);
    final sun = Offset(x, ground - 4 * t * (1 - t) * (ground - r - glow));
    Paint line(double alpha, [double width = 2.5]) => Paint()
      ..style = PaintingStyle.stroke
      ..color = Colors.white.withValues(alpha: alpha)
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(0, ground), Offset(size.width, ground), line(0.28, 1));
    canvas.drawPath(path, line(0.32));
    // The part gone by, brighter.
    canvas.save();
    canvas.clipRect(rtl ? Rect.fromLTRB(x, 0, size.width, size.height) : Rect.fromLTRB(0, 0, x, size.height));
    canvas.drawPath(path, line(0.9));
    canvas.restore();
    final body = night ? const Color(0xFFF1F4FF) : Color(AppPalette.amud.today.$2);
    canvas.drawCircle(sun, r + glow, Paint()..color = body.withValues(alpha: 0.28));
    canvas.drawCircle(sun, r, Paint()..color = body);
  }

  @override
  bool shouldRepaint(_DayLinePainter old) => old.at != at || old.night != night || old.rtl != rtl;
}
