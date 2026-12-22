import 'package:flutter/widgets.dart' show SizedBox;
import 'package:hebcal/hebcal.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../core/day_start.dart';
import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/settings.dart';
import '../home/today.dart';
import '../zmanim/zman_catalog.dart';

/// Portable, versioned data consumed by WidgetKit, Android and the watches.
/// Entries change at calendar/zman boundaries, so native surfaces can advance
/// even when Flutter is not running. An expired timeline is never shown as live.
Map<String, Object?> buildWidgetTimeline(
  AppSettings settings,
  ZmanResolver resolver,
  DateTime now, {
  int days = 8,
}) {
  final loc = settings.location.toLocation();
  final local = tz.TZDateTime.from(now, loc.tzLocation);
  final first = PlainDate(local.year, local.month, local.day);
  final untilDate = first.addDays(days);
  final until = tz.TZDateTime(
    loc.tzLocation,
    untilDate.year,
    untilDate.month,
    untilDate.day,
  );
  final keys = [for (final z in defaultZmanim(settings)) z.key];
  final times = <(String, DateTime)>[];
  // Today's zmanim already past as well: where a countdown starts.
  final past = <DateTime>[
    // Last night's, for the small hours.
    for (final key in keys) ?resolver.compute(key, Zmanim(loc, first.addDays(-1), settings.useElevation)),
  ];
  final boundaries = <int>{now.millisecondsSinceEpoch};
  for (var d = 0; d <= days; d++) {
    final date = first.addDays(d);
    final z = Zmanim(loc, date, settings.useElevation);
    // The day turns over at dawn (see dayAt), or at midnight where there's
    // none.
    final dayStart = dawnFor(z, settings.opinion) ??
        tz.TZDateTime(loc.tzLocation, date.year, date.month, date.day);
    if (dayStart.isAfter(now) && dayStart.isBefore(until)) {
      boundaries.add(dayStart.millisecondsSinceEpoch);
    }
    for (final key in keys) {
      final time = resolver.compute(key, z);
      if (time != null && !time.isAfter(now) && d == 0) past.add(time);
      if (time == null || !time.isAfter(now)) continue;
      times.add((key, time));
      if (time.isBefore(until)) boundaries.add(time.millisecondsSinceEpoch);
    }
    final sunset = z.sunset();
    if (sunset != null && sunset.isAfter(now) && sunset.isBefore(until)) {
      boundaries.add(sunset.millisecondsSinceEpoch);
    }
  }
  times.sort((a, b) => a.$2.compareTo(b.$2));
  final shabbatEvents =
      calendar(
            CalOptions(
              start: HDate.fromAbs(first.abs),
              end: HDate.fromAbs(first.addDays(days + 10).abs),
              location: loc,
              il: settings.location.il,
              candlelighting: true,
              candleLightingMins: settings.candleLightingMins,
              havdalahMins: settings.havdalahOffset,
              useElevation: settings.useElevation,
              noHolidays: true,
            ),
          )
          .whereType<TimedEvent>()
          .toList()
        ..sort((a, b) => a.eventTime.compareTo(b.eventTime));
  final candles = [for (final e in shabbatEvents) if (e.hasFlag(Flags.lightCandles)) e];
  final havdalot = [for (final e in shabbatEvents) if (e is HavdalahEvent) e];
  for (final event in [...candles, ...havdalot]) {
    if (event.eventTime.isAfter(now) && event.eventTime.isBefore(until)) {
      boundaries.add(event.eventTime.millisecondsSinceEpoch);
    }
  }
  final ordered = boundaries.toList()..sort();
  // Everything a widget shows is written here, in the reader's language and
  // spelling, so the native widgets hold no words of their own.
  final text = AppText(lang: settings.uiLanguage, ashkenazi: settings.ashkenaziSpelling, child: const SizedBox());
  final locale = text.hebcalLocale;
  String time(DateTime t) => formatTime(t, loc, hour12: settings.hour12);
  final holidays = _holidays(first, first.addDays(days + 400), settings.location.il, locale);
  final dayCache = <int, List<Map<String, Object?>>>{};
  List<Map<String, Object?>> dayTimes(PlainDate date) => dayCache[date.abs] ??= () {
        final z = Zmanim(loc, date, settings.useElevation);
        return [
          for (final (label, t) in [
            ('Alot', dawnFor(z, settings.opinion)),
            ('Netz', z.sunrise()),
            ('Chatzot', z.chatzot()),
            ('Shkiah', z.sunset()),
            ('Tzeit', resolver.compute(_tzeitFor(settings), z)),
          ])
            if (t != null) {'label': text.tr(label), 'time': time(t), 'at': t.millisecondsSinceEpoch},
        ];
      }();
  final learningCache = <int, List<Map<String, String>>>{};
  List<Map<String, String>> learning(PlainDate date) => learningCache[date.abs] ??= [
        for (final name in settings.learningSchedules)
          if (_lookup(name, HDate.fromAbs(date.abs), settings.location.il) case final ev?)
            {'title': text.tr(learningScheduleTitles[name] ?? name), 'text': ev.render(locale)},
      ].take(3).toList();
  return {
    'version': 1,
    'labels': {
      'nextZman': text.tr('Next zman'),
      'zmanim': text.tr('Zmanim'),
      'learning': text.tr('Daily learning'),
      'omer': text.tr('Sefirat HaOmer'),
      'shabbat': text.tr('Shabbat & Yom Tov'),
      'candles': text.tr('Candle lighting'),
      'havdalah': text.tr('Havdalah'),
      'stale': text.tr('Open Amud to refresh'),
    },
    'generatedAt': now.millisecondsSinceEpoch,
    'validUntil': until.millisecondsSinceEpoch,
    'location': settings.location.name,
    'tzid': settings.location.tzid,
    'entries': [
      for (final stamp in ordered)
        (() {
          final instant = DateTime.fromMillisecondsSinceEpoch(
            stamp,
            isUtc: true,
          );
          final date = Zmanim.makeSunsetAwareHDate(
            loc,
            instant,
            settings.useElevation,
          );
          final prayerDate = dayAt(instant, loc, useElevation: settings.useElevation, opinion: settings.opinion);
          final prayerDay = prayerDate.abs;
          final next = times.where((z) => z.$2.isAfter(instant)).firstOrNull;
          final previous = [...past, for (final t in times) t.$2].where((t) => !t.isAfter(instant)).fold<DateTime?>(
              null, (a, t) => a == null || t.isAfter(a) ? t : a);
          final pz = Zmanim(loc, prayerDate, settings.useElevation);
          final chatzot = pz.chatzot(), sunset = pz.sunset();
          final service = chatzot != null && instant.isBefore(chatzot)
              ? 'shacharit'
              : sunset != null && instant.isBefore(sunset)
                  ? 'mincha'
                  : 'maariv';
          final havdalah = havdalot.where((e) => e.eventTime.isAfter(instant)).firstOrNull;
          final omer = omerDay(date);
          final today = holidays.where((h) => h.date.isSameDate(date)).map((h) => h.name).toSet();
          final coming = holidays.where((h) => h.major && h.date.abs() > date.abs()).firstOrNull;
          final inDays = coming == null ? 0 : coming.date.abs() - date.abs();
          final candle = candles
              .where((e) => e.eventTime.isAfter(instant))
              .firstOrNull;
          final en = settings.uiLanguage == UiLanguage.en;
          String nextTime(String key) {
            final t = times.where((z) => z.$1 == key && z.$2.isAfter(instant)).firstOrNull;
            return t == null ? '' : formatTime(t.$2, loc, hour12: settings.hour12);
          }

          return <String, Object?>{
            'at': stamp,
            'prayerDay': prayerDay,
            'hebrewDate': date.renderGematriya(true),
            'dateLabel': date.render(locale),
            'parsha': upcomingParsha(date, settings.location.il, locale).name,
            'omer': omer,
            'omerText': omer > 0 ? text.tr('Day {n} of the Omer', {'n': omer}) : '',
            'nextZman': next == null
                ? ''
                : (en ? resolver.name(next.$1) : resolver.nameHe(next.$1)),
            'nextZmanAt': next?.$2.millisecondsSinceEpoch,
            // Where the countdown to the next zman starts: the one before it.
            'prevZmanAt': previous?.millisecondsSinceEpoch,
            'nextZmanTime': next == null
                ? ''
                : formatTime(next.$2, loc, hour12: settings.hour12),
            // Read by the Android App Functions (spoken answers) as well.
            'sunriseTime': nextTime('sunrise'),
            'sunsetTime': nextTime('sunset'),
            'candleLightingAt': candle?.eventTime.millisecondsSinceEpoch,
            'candleLighting': candle == null
                ? ''
                : '${candle.getDate().render(locale)} · ${formatTime(candle.eventTime, loc, hour12: settings.hour12)}',
            'candleTime': candle == null ? '' : time(candle.eventTime),
            'havdalahAt': havdalah?.eventTime.millisecondsSinceEpoch,
            'havdalahTime': havdalah == null ? '' : time(havdalah.eventTime),
            // The service for this time of day (as on the home screen) and the
            // button that opens it.
            'service': service,
            'serviceLabel': text.tr(switch (service) { 'shacharit' => 'Shacharit', 'mincha' => 'Mincha', _ => 'Maariv' }),
            'dayTimes': dayTimes(prayerDate),
            'holiday': today.join(' · '),
            'countdown': coming == null
                ? ''
                : inDays == 1
                    ? text.tr('{name} tomorrow', {'name': coming.base})
                    : text.tr('{name} in {n} days', {'name': coming.base, 'n': inDays}),
            'learning': learning(prayerDate),
          };
        })(),
    ],
  };
}

Map<String, Object?>? activeWidgetEntry(
  Map<String, Object?> timeline,
  DateTime now,
) {
  final stamp = now.millisecondsSinceEpoch;
  if ((timeline['validUntil'] as num).toInt() <= stamp) return null;
  Map<String, Object?>? found;
  for (final value in timeline['entries'] as List) {
    final entry = (value as Map).cast<String, Object?>();
    if ((entry['at'] as num).toInt() > stamp) break;
    found = entry;
  }
  return found;
}

/// The nightfall shown on the day bar, by the zmanim opinion.
String _tzeitFor(AppSettings s) => switch (s.opinion) {
      ZmanimOpinion.baalHatanya => 'tzeitBaalHatanya',
      _ when inNewYorkArea(s.location.latitude, s.location.longitude) => 'tzeit50',
      _ => 'tzeit8_5',
    };

Event? _lookup(String name, HDate hd, bool il) {
  try {
    return DailyLearning.lookup(name, hd, il);
  } catch (_) {
    return null;
  }
}

/// A day with a holiday, fast or Rosh Chodesh on it; [major] ones are what a
/// countdown counts toward (the first day of each).
typedef _Holiday = ({HDate date, String name, String base, bool major});

List<_Holiday> _holidays(PlainDate from, PlainDate to, bool il, String locale) {
  final out = <_Holiday>[];
  final counted = <String>{};
  for (final e in calendar(CalOptions(start: HDate.fromAbs(from.abs), end: HDate.fromAbs(to.abs), il: il))) {
    final f = e.getFlags();
    if (f & (Flags.chag | Flags.minorHoliday | Flags.majorFast | Flags.minorFast | Flags.roshChodesh | Flags.cholHamoed | Flags.modernHoliday | Flags.specialShabbat) == 0) continue;
    if (e.hasFlag(Flags.erev) && !e.hasFlag(Flags.chag)) continue;
    final base = e.basename();
    final major = f & (Flags.chag | Flags.minorHoliday | Flags.majorFast) != 0 && !e.hasFlag(Flags.cholHamoed);
    // Each holiday's first day only, for the countdown: once a year.
    final key = '$base ${e.getDate().getFullYear()}';
    out.add((date: e.getDate(), name: e.render(locale), base: Locale.gettext(base, locale), major: major && counted.add(key)));
  }
  return out;
}
