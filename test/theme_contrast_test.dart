import 'package:amud/core/native.dart';
import 'package:amud/core/settings.dart';
import 'package:amud/core/theme.dart';
import 'package:amud/features/zmanim/day_sky.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return ((x > y ? x : y) + 0.05) / ((x > y ? y : x) + 0.05);
}

void main() {
  test("white reads on Home's sky at every hour, in light and dark", () {
    final day = DateTime.utc(2027, 1, 12);
    final rise = day.add(const Duration(hours: 7, minutes: 19)), set = day.add(const Duration(hours: 16, minutes: 49));
    for (var m = 0; m < 24 * 60; m += 5) {
      final sky = DaySky.at(day.add(Duration(minutes: m)), rise: rise, set: set);
      for (final dim in [false, true]) {
        final (top, bottom) = sky.ground(dim: dim);
        expect(_contrast(Colors.white, top), greaterThan(5), reason: '${m ~/ 60}:${m % 60}, dim $dim');
        expect(_contrast(Colors.white, bottom), greaterThan(5), reason: '${m ~/ 60}:${m % 60}, dim $dim');
      }
    }
  });

  for (final brightness in Brightness.values) {
    for (final p in AppPalette.values) {
      test('${p.label}, ${brightness.name}: text and accents read on the page and on cards', () {
        final c = buildTheme(AppSettings(palette: p), brightness).colorScheme;
        for (final ground in [c.surface, c.surfaceContainerLow]) {
          expect(_contrast(c.onSurface, ground), greaterThan(7));
          expect(_contrast(c.onSurfaceVariant, ground), greaterThan(4.5));
          expect(_contrast(c.primary, ground), greaterThan(4.5));
          expect(_contrast(c.tertiary, ground), greaterThan(4.5));
        }
        expect(_contrast(c.onPrimary, c.primary), greaterThan(4.5));
        // iOS 26's filled buttons, which are always written on in white.
        expect(_contrast(Colors.white, filledTint(c.primary)), greaterThan(4.5));
        expect(_contrast(c.onPrimaryContainer, c.primaryContainer), greaterThan(4.5));
        expect(_contrast(c.onTertiaryContainer, c.tertiaryContainer), greaterThan(4.5));
      });
    }
  }
}
