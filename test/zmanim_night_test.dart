import 'package:amud/core/day_start.dart';
import 'package:amud/core/settings.dart';
import 'package:amud/features/zmanim/zman_catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebcal/hebcal.dart';
import 'package:timezone/timezone.dart' as tz;

void main() {
  setUpAll(initHebcal);

  test("a day's midnight (chatzot halailah) is tonight's, after its sunset", () {
    final loc = SavedLocation.newYork.toLocation();
    final z = Zmanim(loc, PlainDate(2026, 10, 2), false);
    final midnight = builtInByKey['chatzotNight']!.compute(z)!;
    final tomorrow = Zmanim(loc, PlainDate(2026, 10, 3), false);
    expect(midnight.isAfter(z.sunset()!), isTrue);
    expect(midnight.isBefore(tomorrow.sunrise()!), isTrue);
  });

  group('the day turns over at dawn by the opinion, not midnight', () {
    final loc = SavedLocation.newYork.toLocation();
    DateTime at(int day, int h, int m) => tz.TZDateTime(loc.tzLocation, 2026, 10, day, h, m);
    PlainDate day(DateTime t, ZmanimOpinion o) => dayAt(t, loc, useElevation: false, opinion: o);

    test('after midnight it is still the night before', () {
      expect(day(at(3, 1, 0), ZmanimOpinion.gra), PlainDate(2026, 10, 2));
      expect(day(at(2, 23, 0), ZmanimOpinion.gra), PlainDate(2026, 10, 2));
    });

    test('at dawn the new day begins', () {
      for (final o in ZmanimOpinion.values) {
        final dawn = dawnFor(Zmanim(loc, PlainDate(2026, 10, 3), false), o)!;
        expect(day(dawn.subtract(const Duration(minutes: 1)), o), PlainDate(2026, 10, 2), reason: o.name);
        expect(day(dawn.add(const Duration(minutes: 1)), o), PlainDate(2026, 10, 3), reason: o.name);
      }
    });
  });

  group('tzeis in the New York area is 50 minutes after sunset', () {
    const baltimore = SavedLocation(name: 'Baltimore', latitude: 39.29, longitude: -76.61, tzid: 'America/New_York', countryCode: 'US');
    const lakewood = SavedLocation(name: 'Lakewood', latitude: 40.096, longitude: -74.217, tzid: 'America/New_York', countryCode: 'US');

    test('the area reaches Lakewood, Monsey and Kiryas Joel, not Baltimore', () {
      expect(inNewYorkArea(40.678, -73.944), isTrue); // Brooklyn
      expect(inNewYorkArea(40.096, -74.217), isTrue); // Lakewood
      expect(inNewYorkArea(41.111, -74.068), isTrue); // Monsey
      expect(inNewYorkArea(41.342, -74.168), isTrue); // Kiryas Joel
      expect(inNewYorkArea(39.29, -76.61), isFalse); // Baltimore
      expect(inNewYorkArea(31.769, 35.216), isFalse); // Jerusalem
    });

    test('nightfall and the zmanim list', () {
      final z = Zmanim(lakewood.toLocation(), PlainDate(2026, 12, 21), false);
      expect(defaultTzeit(z, ZmanimOpinion.gra), z.sunsetOffset(50, true));
      expect(defaultTzeit(z, ZmanimOpinion.gra)!.difference(z.sunset()!).inMinutes, inInclusiveRange(49, 50));
      expect(defaultTzeit(z, ZmanimOpinion.baalHatanya), z.tzeit(8.5), reason: "Chabad's luach keeps its own");
      final elsewhere = Zmanim(baltimore.toLocation(), PlainDate(2026, 12, 21), false);
      expect(defaultTzeit(elsewhere, ZmanimOpinion.gra), elsewhere.tzeit(8.5));
      List<String> keys(AppSettings s) => [for (final d in defaultZmanim(s)) d.key];
      const ny = AppSettings(location: lakewood);
      expect(keys(ny), allOf(contains('tzeit50'), isNot(contains('tzeit8_5')), isNot(contains('tzeit7_083'))));
      expect(keys(ny.copyWith(opinion: ZmanimOpinion.mga)), containsAll(['tzeit50', 'tzeit72']));
      expect(keys(ny.copyWith(opinion: ZmanimOpinion.baalHatanya)), allOf(contains('tzeitBaalHatanya'), isNot(contains('tzeit50'))));
      expect(keys(const AppSettings(location: baltimore)), allOf(contains('tzeit8_5'), isNot(contains('tzeit50'))));
    });

    test('Havdalah: 50 minutes there unless chosen, nightfall elsewhere', () {
      const ny = AppSettings(location: lakewood);
      expect(ny.havdalahOffset, 50);
      expect(ny.copyWith(havdalahMins: () => 0).havdalahOffset, isNull, reason: 'nightfall, chosen');
      expect(ny.copyWith(havdalahMins: () => 72).havdalahOffset, 72);
      expect(const AppSettings(location: baltimore).havdalahOffset, isNull);
      expect(ny.copyWith(opinion: ZmanimOpinion.baalHatanya).havdalahOffset, isNull, reason: 'Baal HaTanya keeps nightfall');
      expect(AppSettings.fromJson(ny.copyWith(havdalahMins: () => 0).toJson()).havdalahOffset, isNull, reason: 'kept through a save');
    });
  });
}
