import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:hebcal/hebcal.dart';

import '../../../core/format.dart';
import '../../../core/l10n.dart';
import '../../../core/providers.dart';
import '../../../core/settings.dart';
import '../../../core/split_row.dart';
import '../../../core/theme.dart';
import '../../../core/titles.dart';
import '../../siddur/today_summary.dart';
import '../../zmanim/zman_catalog.dart';
import '../today.dart';
import '../../../core/native.dart';

/// The prayer for this time of day, large, with how long it's still open and
/// a button that opens it: the first thing Home answers. The day's other two
/// services are under it.
class NextUpCard extends ConsumerWidget {
  const NextUpCard({super.key});

  /// The deadlines still ahead for [service], by the zmanim [opinion].
  static List<String> deadlines(String service, ZmanimOpinion opinion) => switch ((service, opinion)) {
        ('shacharit', ZmanimOpinion.mga) => ['sofZmanShmaMGA', 'sofZmanTfillaMGA', 'chatzot'],
        ('shacharit', ZmanimOpinion.baalHatanya) => ['sofZmanShmaBaalHatanya', 'sofZmanTfilaBaalHatanya', 'chatzot'],
        ('shacharit', _) => ['sofZmanShma', 'sofZmanTfilla', 'chatzot'],
        ('mincha', ZmanimOpinion.baalHatanya) => ['minchaGedolaBaalHatanya', 'plagHaminchaBaalHatanya', 'sunset'],
        ('mincha', _) => ['minchaGedola', 'plagHaMincha', 'sunset'],
        _ => ['chatzotNight'],
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(todaySnapshotProvider);
    final s = ref.watch(settingsProvider);
    final names = ref.watch(zmanResolverProvider);
    final theme = Theme.of(context);
    final service = currentServiceKey(t);
    // The two coming next, not those already past.
    final ahead = [
      for (final k in deadlines(service, s.opinion))
        if (t.zmanim[k] case final at? when at.isAfter(t.now)) (k, at),
    ].take(2).toList();
    final quiet = theme.colorScheme.onSurfaceVariant;
    final (en, he) = _names[service]!;
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: isMaterialPlatform
          // Material Expressive: a rounder, livelier shape for the main card.
          ? const RoundedRectangleBorder(
              borderRadius: BorderRadiusDirectional.only(
                topStart: Radius.circular(36),
                topEnd: Radius.circular(20),
                bottomStart: Radius.circular(20),
                bottomEnd: Radius.circular(36),
              ),
            )
          : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          onTap: () => context.push('/pray/$service'),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              PrayerTitleText(
                en,
                he,
                fitWords: true,
                crossAxisAlignment: CrossAxisAlignment.center,
                enStyle: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700),
                heStyle: theme.textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.w700, height: 1.25),
              ),
              for (final (i, (k, at)) in ahead.indexed)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: SplitRow(crossAxisAlignment: CrossAxisAlignment.center, children: [
                    Text(names.label(k), style: theme.textTheme.bodyMedium?.copyWith(color: i == 0 ? null : quiet)),
                    Text.rich(
                      TextSpan(children: [
                        if (i == 0)
                          TextSpan(
                              text: '${context.tr('in {time}', {'time': formatCountdown(at.difference(t.now))})}   ',
                              style: TextStyle(color: theme.colorScheme.tertiary, fontWeight: FontWeight.w600)),
                        TextSpan(
                            text: keepTogether(formatTime(at, t.location, hour12: s.hour12)),
                            style: const TextStyle(fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()])),
                      ]),
                      style: theme.textTheme.bodyMedium?.copyWith(color: i == 0 ? null : quiet),
                    ),
                  ]),
                ),
              const SizedBox(height: 16),
              NativeButton.filled(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                onPressed: () => context.push('/pray/$service'),
                child: Text(context.tr('Open {service}', {'service': context.prayerTitle(s, en, he)}), textAlign: TextAlign.center),
              ),
            ]),
          ),
        ),
        Divider(height: 1, color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6)),
        // The day's other two, each with when its time next comes.
        Row(children: [
          for (final other in _names.keys)
            if (other != service) Expanded(child: _other(context, ref, t, s, other)),
        ]),
      ]),
    );
  }

  static const _names = {
    'shacharit': ('Shacharit', 'שחרית'),
    'mincha': ('Mincha', 'מנחה'),
    'maariv': ('Maariv', 'ערבית'),
  };

  Widget _other(BuildContext context, WidgetRef ref, TodaySnapshot t, AppSettings s, String service) {
    final theme = Theme.of(context);
    final (en, he) = _names[service]!;
    DateTime? on(Zmanim z) => switch (service) {
          'shacharit' => z.sunrise(),
          'mincha' => s.opinion == ZmanimOpinion.baalHatanya ? z.minchaGedolaBaalHatanya() : z.minchaGedola(),
          _ => defaultTzeit(z, s.opinion),
        };
    var at = on(ref.watch(zmanimProvider(t.civil)));
    if (at == null || !at.isAfter(t.now)) at = on(ref.watch(zmanimProvider(t.civil.addDays(1))));
    String? when;
    if (at != null) {
      final time = keepTogether(formatTime(at, t.location, hour12: s.hour12));
      when = switch (service) {
        'shacharit' => '${context.tr('Netz')} $time',
        'mincha' => context.tr('From {time}', {'time': time}),
        _ => '${context.tr('Tzeit')} $time',
      };
    }
    Widget line(String text, TextStyle? style) =>
        FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Text(text, maxLines: 1, style: style));
    return InkWell(
      onTap: () => context.push('/pray/$service'),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 12, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          line(context.prayerTitle(s, en, he),
              theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600, fontFamily: context.prayerTitleIsHebrew(s) ? s.hebrewFont : null)),
          if (when != null) line(when, theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        ]),
      ),
    );
  }
}
