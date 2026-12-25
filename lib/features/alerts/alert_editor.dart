import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:siddur_engine/siddur_engine.dart';

import '../../core/adaptive.dart';
import '../../core/settings.dart';
import '../zmanim/zman_catalog.dart';
import 'alerts.dart';
import '../../core/l10n.dart';
import '../../core/native.dart';

const _presets = <(String, String)>[
  ('Every day', 'true'),
  ('Weekdays (not Shabbat/Yom Tov)', '!shabbat && !yomTov'),
  ('Erev Shabbat', 'erevShabbat'),
  ('Shabbat & Yom Tov', 'shabbat || yomTov'),
  ('Fast days', 'fastDay'),
  ('During the Omer', 'omer'),
  ('Rosh Chodesh', 'roshChodesh'),
  ('Mondays & Thursdays', 'monThu'),
];

Future<void> showAlertEditor(BuildContext context, WidgetRef ref, {ZmanAlert? existing, String? zmanKey}) =>
    showNativeSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => _AlertEditor(existing: existing, zmanKey: zmanKey),
    );

class _AlertEditor extends ConsumerStatefulWidget {
  final ZmanAlert? existing;
  final String? zmanKey;
  const _AlertEditor({this.existing, this.zmanKey});

  @override
  ConsumerState<_AlertEditor> createState() => _AlertEditorState();
}

class _AlertEditorState extends ConsumerState<_AlertEditor> {
  late String zmanKey = widget.existing?.zmanKey ?? widget.zmanKey ?? 'sofZmanShma';
  late int offset = widget.existing?.offsetMinutes ?? -15;
  late final _title = TextEditingController(text: widget.existing?.title ?? '');
  late final _when = TextEditingController(text: widget.existing?.when ?? 'true');
  String? _whenError;

  @override
  Widget build(BuildContext context) {
    final names = ref.watch(zmanResolverProvider);
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(context.tr(widget.existing == null ? 'New zman alert' : 'Edit alert'), style: theme.textTheme.titleLarge),
            const SizedBox(height: 12),
            NativeDropdown<String>(
              value: zmanKey,
              label: context.tr('Zman'),
              items: names.allKeys.toList(),
              onChanged: (v) => setState(() => zmanKey = v),
            ),
            const SizedBox(height: 12),
            Text(context.tr(offset == 0 ? 'Notify at the zman' : (offset < 0 ? 'Notify {n} min before' : 'Notify {n} min after'), {'n': offset.abs()})),
            NativeSlider(
              value: offset.toDouble(),
              min: -120,
              max: 120,
              divisions: 240,
              label: '$offset',
              onChanged: (v) => setState(() => offset = v.round()),
            ),
            ChoiceChips<int>(
              options: [
                for (final m in const [-60, -30, -15, -10, -5, 0, 5, 10, 30])
                  (m, context.tr(m == 0 ? 'At the zman' : (m < 0 ? '{n} min before' : '{n} min after'), {'n': m.abs()})),
              ],
              selected: offset,
              runSpacing: 0,
              onChanged: (m) => setState(() => offset = m),
            ),
            const SizedBox(height: 12),
            TextField(controller: _title, decoration: InputDecoration(labelText: context.tr('Title'), hintText: names.name(zmanKey))),
            const SizedBox(height: 12),
            SheetLabel(context.tr('Only on')),
            ChoiceChips<String>(
              options: [for (final (label, expr) in _presets) (expr, context.tr(label))],
              selected: _when.text,
              onChanged: (expr) => setState(() => _when.text = expr),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _when,
              style: const TextStyle(fontFamily: 'monospace'),
              decoration: InputDecoration(
                labelText: context.tr('Condition (advanced)'),
                helperText: 'e.g. !shabbat && (roshChodesh || dow in [1, 4])',
                errorText: _whenError,
              ),
              onChanged: (_) => setState(() => _whenError = null),
            ),
            const SizedBox(height: 16),
            NativeButton.filled(
              onPressed: () async {
                try {
                  Condition.parse(_when.text.trim().isEmpty ? 'true' : _when.text.trim());
                } catch (e) {
                  setState(() => _whenError = '$e');
                  return;
                }
                final backend = ref.read(notificationBackendProvider), scheduler = ref.read(alertSchedulerProvider);
                final exact = ref.read(settingsProvider).exactAlarms;
                final a = ZmanAlert(
                  id: widget.existing?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
                  title: _title.text.trim().isEmpty ? names.name(zmanKey) : _title.text.trim(),
                  zmanKey: zmanKey,
                  offsetMinutes: offset,
                  when: _when.text.trim().isEmpty ? 'true' : _when.text.trim(),
                  enabled: widget.existing?.enabled ?? true,
                );
                ref.read(alertsProvider.notifier).upsert(a);
                Navigator.pop(context);
                // Asked once it's saved, so a question left unanswered never
                // loses it, and planned again now that it may show.
                await backend.requestPermission(exact: exact);
                await scheduler.reschedule();
              },
              child: Text(context.tr('Save alert')),
            ),
          ]),
        ),
      ),
    );
  }
}
