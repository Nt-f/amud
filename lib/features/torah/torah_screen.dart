import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/adaptive.dart';
import '../../core/glass.dart';
import '../../core/l10n.dart';
import '../../core/search.dart';
import '../../core/settings.dart';
import '../search/search_sources.dart';
import '../tehillim/tehillim_card.dart';
import 'learning_segments.dart';
import 'shnayim_mikra_screen.dart';

/// The Torah tab: Chumash (Shnayim Mikra) and Tehillim, read here; the other
/// sefarim, read in OpenScroll; and the measures.
class TorahScreen extends ConsumerWidget {
  const TorahScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = SearchQuery(ref.watch(pageSearchProvider('torah')));
    return Scaffold(
      extendBodyBehindAppBar: isLiquidGlass,
      appBar: GlassAppBar(
        large: true,
        title: Text(context.tr('Torah')),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(PageSearchBar.height),
          child: PageSearchBar(page: 'torah', hint: context.tr('Search books and texts')),
        ),
      ),
      body: Builder(builder: (context) => !query.isEmpty
          ? ListView(padding: pagePadding(context, const EdgeInsets.only(bottom: 32)), children: [
              SearchResults(
                  query: query.raw, hebrewFont: ref.watch(settingsProvider.select((s) => s.hebrewFont)), groups: torahResults(context, ref, query)),
            ])
          : ListView(padding: pagePadding(context, const EdgeInsets.fromLTRB(16, 4, 16, 32)), children: [
              const ShnayimMikraTile(),
              const SizedBox(height: 12),
              const TehillimCard(),
              const SizedBox(height: 12),
              const LearningSegmentsCard(),
              const SizedBox(height: 12),
              Card(
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  leading: Icon(Icons.straighten, color: Theme.of(context).colorScheme.primary),
                  title: Text(context.tr('Shiurim')),
                  subtitle: Text(context.tr("Kezayis, revi'is, amah and every other measure, by each posek")),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/torah/shiurim'),
                ),
              ),
            ])),
    );
  }
}
