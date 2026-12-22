import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/format.dart';
import '../../../core/l10n.dart';
import '../../../core/settings.dart';
import '../../../core/split_row.dart';
import '../../../core/theme.dart';
import '../../siddur/today_summary.dart';
import '../../zmanim/zman_catalog.dart';
import '../today.dart';

/// The prayer for this time of day, large, with how long it's still open and
/// a button that opens it: the first thing Home answers.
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
    final title = context.tr(switch (service) { 'shacharit' => 'Shacharit', 'mincha' => 'Mincha', _ => 'Maariv' });
    // The two coming next, not those already past.
    final ahead = [
      for (final k in deadlines(service, s.opinion))
        if (t.zmanim[k] case final at? when at.isAfter(t.now)) (k, at),
    ].take(2).toList();
    final quiet = theme.colorScheme.onSurfaceVariant;
    final expressive = isMaterialPlatform;
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: expressive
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
      child: InkWell(
        onTap: () => context.push('/pray/$service'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.tr('Next up'), style: theme.textTheme.labelLarge?.copyWith(color: quiet)),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(title, style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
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
            Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton.icon(
                onPressed: () => context.push('/pray/$service'),
                icon: const Icon(Icons.menu_book_outlined, size: 18),
                label: Text(title),
              ),
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                    backgroundColor: theme.colorScheme.surfaceContainerHigh, foregroundColor: theme.colorScheme.onSurface),
                onPressed: () => context.go('/zmanim'),
                icon: const Icon(Icons.schedule, size: 18),
                label: Text(context.tr('Zmanim')),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}
