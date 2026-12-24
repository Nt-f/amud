import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hebcal/hebcal.dart';

import '../../core/l10n.dart';
import '../../core/settings.dart';
import '../home/today.dart';
import '../learning/openscroll.dart';
import '../../core/native.dart';

/// A kind of sefer in the Torah tab. It opens at [page] of OpenScroll, and
/// its day's learning is [schedule]'s.
typedef LearningSegment = ({String id, String en, String he, IconData icon, String page, String? schedule});

const learningSegments = <LearningSegment>[
  (id: 'gemara', en: 'Gemara', he: 'גמרא', icon: Icons.library_books_outlined, page: 'library/talmud-bavli', schedule: 'dafYomi'),
  (id: 'mishnah', en: 'Mishnah', he: 'משנה', icon: Icons.format_list_numbered, page: 'library/mishnios', schedule: 'mishnaYomi'),
  (id: 'kitzur', en: 'Kitzur Shulchan Aruch', he: 'קיצור שולחן ערוך', icon: Icons.gavel_outlined, page: 'library/halachah/kitzur-shulchan-aruch', schedule: 'kitzurShulchanAruch'),
  (id: 'rambam', en: 'Rambam', he: 'רמב״ם', icon: Icons.menu_book_outlined, page: 'library/rambam', schedule: 'rambam1'),
  (id: 'mussar', en: 'Mussar', he: 'מוסר', icon: Icons.self_improvement, page: 'library/jewish-thought', schedule: 'chofetzChaim'),
];

/// The Torah tab's sefarim, on one card since they all open in OpenScroll:
/// each with today's learning under its name and a button straight to it.
class LearningSegmentsCard extends ConsumerWidget {
  const LearningSegmentsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final t = ref.watch(todaySnapshotProvider);
    final il = ref.watch(settingsProvider.select((s) => s.location.il));
    final heUi = context.uiLanguage != UiLanguage.en;
    String? reading(LearningSegment g) {
      try {
        return DailyLearning.lookup(g.schedule!, t.hdate, il)?.renderBrief(context.hebcalLocale);
      } catch (_) {
        return null;
      }
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(children: [
        ListTile(
          title: Text('OpenScroll', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          subtitle: Text(context.tr('Learn in the OpenScroll app or on the web')),
          trailing: NativeIconButton(
            tooltip: context.tr('Continue where you left off'),
            icon: Icon(Icons.play_circle_outline, color: theme.colorScheme.primary),
            onPressed: () => openOpenScroll('continue'),
          ),
          onTap: () => openOpenScroll('today'),
        ),
        for (final g in learningSegments) ...[
          Divider(height: 1, indent: 16, endIndent: 16, color: theme.colorScheme.outlineVariant.withValues(alpha: 0.55)),
          Builder(builder: (context) {
            final today = reading(g);
            final page = g.schedule == null ? null : learningPage(g.schedule!, t.civil);
            return ListTile(
              leading: Icon(g.icon, color: theme.colorScheme.primary),
              title: Text(heUi ? g.he : context.term(g.en)),
              subtitle: today == null ? null : Text('${context.tr('Today')}: $today'),
              trailing: today == null || page == null
                  ? null
                  : IconButton.filledTonal(
                      tooltip: context.tr('Today’s learning'),
                      icon: const Icon(Icons.today),
                      onPressed: () => openOpenScroll(page),
                    ),
              onTap: () => openOpenScroll(g.page),
            );
          }),
        ],
      ]),
    );
  }
}
