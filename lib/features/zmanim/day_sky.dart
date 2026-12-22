import 'package:flutter/material.dart';

/// The moon's age as a fraction of its month: 0 new, 0.5 full. From the
/// mean synodic month and a known new moon; close enough to draw it.
double moonPhaseAt(DateTime t) {
  const synodic = 29.530588853;
  final days = t.toUtc().difference(DateTime.utc(2000, 1, 6, 18, 14)).inMinutes / 1440;
  return (days / synodic) % 1;
}

/// Where the sky is at a moment: its colors, and where the sun or moon is
/// on its arc (0 at the eastern horizon, 1 at the western).
class DaySky {
  final Color top;
  final Color bottom;

  /// A glow along the horizon at dawn and dusk.
  final Color glow;

  /// The sun's place on its arc, by day; null at night.
  final double? sun;

  /// The moon's place across the night; null by day.
  final double? moon;

  /// How dark it is: 0 by day, 1 at night, for the stars and the text.
  final double night;
  const DaySky(this.top, this.bottom, this.glow, {this.sun, this.moon, required this.night});

  bool get dark => night > 0.45;

  static const _night = (Color(0xFF050A24), Color(0xFF16204A));
  static const _dawn = (Color(0xFF283271), Color(0xFFE79A86));
  static const _sunrise = (Color(0xFF5C8FD8), Color(0xFFFFCB8E));
  static const _day = (Color(0xFF3F97E3), Color(0xFFBFE4FF));
  static const _golden = (Color(0xFF5E86CC), Color(0xFFFFC77D));
  static const _sunset = (Color(0xFF3A3A86), Color(0xFFFF8358));
  static const _dusk = (Color(0xFF151A48), Color(0xFF5B3C7E));

  factory DaySky.at(DateTime? now, {DateTime? alot, DateTime? rise, DateTime? set, DateTime? tzeit}) {
    if (now == null || rise == null || set == null) return DaySky(_day.$1, _day.$2, Colors.transparent, night: 0);
    final a = alot ?? rise.subtract(const Duration(minutes: 72));
    final tz = tzeit ?? set.add(const Duration(minutes: 40));
    final hour = const Duration(hours: 1);
    // Key moments and their colors; the sky blends between neighbours.
    final stops = <(DateTime, (Color, Color), Color, double)>[
      (a.subtract(hour), _night, Colors.transparent, 1),
      (a, _night, const Color(0x00E79A86), 1),
      (rise.subtract(const Duration(minutes: 20)), _dawn, const Color(0x66FF9A7A), 0.6),
      (rise, _sunrise, const Color(0x55FFB36B), 0.15),
      (rise.add(hour), _day, Colors.transparent, 0),
      (set.subtract(hour), _day, Colors.transparent, 0),
      (set.subtract(const Duration(minutes: 25)), _golden, const Color(0x44FFB45C), 0.05),
      (set, _sunset, const Color(0x77FF6E4A), 0.3),
      (tz, _dusk, const Color(0x337A4AA0), 0.8),
      (tz.add(hour), _night, Colors.transparent, 1),
    ];
    var colors = _night;
    var glow = Colors.transparent;
    var night = 1.0;
    for (var i = 0; i < stops.length - 1; i++) {
      final (t0, c0, g0, n0) = stops[i];
      final (t1, c1, g1, n1) = stops[i + 1];
      if (!now.isBefore(t0) && now.isBefore(t1)) {
        final f = now.difference(t0).inSeconds / t1.difference(t0).inSeconds;
        colors = (Color.lerp(c0.$1, c1.$1, f)!, Color.lerp(c0.$2, c1.$2, f)!);
        glow = Color.lerp(g0, g1, f)!;
        night = n0 + (n1 - n0) * f;
        break;
      }
    }
    final day = set.difference(rise).inSeconds;
    final sun = now.difference(rise).inSeconds / day;
    double? moon;
    if (sun < 0 || sun > 1) {
      // Across the night, from shkiah to the next netz (a day on).
      final dusk = sun > 1 ? set : set.subtract(const Duration(days: 1));
      final dawn = sun > 1 ? rise.add(const Duration(days: 1)) : rise;
      moon = now.difference(dusk).inSeconds / dawn.difference(dusk).inSeconds;
    }
    return DaySky(colors.$1, colors.$2, glow, sun: sun >= -0.06 && sun <= 1.06 ? sun : null, moon: moon, night: night);
  }

  /// The sky as a ground for white text (Home's date): the same colours,
  /// each deepened toward navy until white reads on it at every hour, and
  /// further on a dark page ([dim]), where a noon sky would glare.
  (Color, Color) ground({bool dim = false}) => (_deepened(top, dim), _deepened(Color.lerp(top, bottom, 0.4)!, dim));

  static Color _deepened(Color c, bool dim) {
    const navy = Color(0xFF0E2154);
    var out = c;
    for (var i = 1; i <= 20 && 1.05 / (out.computeLuminance() + 0.05) < (dim ? 10.5 : 6); i++) {
      out = Color.lerp(c, navy, i / 20)!;
    }
    return out;
  }
}
