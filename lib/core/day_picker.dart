import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'l10n.dart';
import 'native.dart';

/// iOS's calendar in a sheet: a month at a time, swiped or stepped through,
/// with wheels for a month far off. Drawn by Flutter: UIKit's own closed the
/// app on a real iPhone, inside a page and in a sheet of its own.
Future<DateTime?> showGlassDayPicker(BuildContext context,
    {required DateTime initial, required DateTime first, required DateTime last, String? title}) {
  FocusManager.instance.primaryFocus?.unfocus();
  var day = _clamp(DateUtils.dateOnly(initial), DateUtils.dateOnly(first), DateUtils.dateOnly(last));
  return showNativeDialog<DateTime>(
    context: context,
    builder: (ctx) => NativeDialog(
      title: Text(title ?? ctx.tr('Choose date')),
      content: DayCalendar(initial: day, first: DateUtils.dateOnly(first), last: DateUtils.dateOnly(last), onChanged: (d) => day = d),
      actions: [
        NativeDialogAction(ctx.tr('Cancel'), onPressed: () => Navigator.pop(ctx)),
        NativeDialogAction(ctx.tr('Done'), primary: true, onPressed: () => Navigator.pop(ctx, day)),
      ],
    ),
  );
}

DateTime _clamp(DateTime d, DateTime a, DateTime b) => d.isBefore(a) ? a : (d.isAfter(b) ? b : d);

class DayCalendar extends StatefulWidget {
  final DateTime initial, first, last;
  final ValueChanged<DateTime> onChanged;
  const DayCalendar({super.key, required this.initial, required this.first, required this.last, required this.onChanged});

  @override
  State<DayCalendar> createState() => _DayCalendarState();
}

class _DayCalendarState extends State<DayCalendar> {
  late DateTime _day = widget.initial;
  late int _page = _pageOf(widget.initial);
  late PageController _pages = PageController(initialPage: _page);
  bool _wheels = false;

  static const _row = 44.0;

  int _pageOf(DateTime d) => DateUtils.monthDelta(widget.first, d);
  int get _count => _pageOf(widget.last) + 1;
  DateTime _month(int page) => DateTime(widget.first.year, widget.first.month + page);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _pick(DateTime d) {
    setState(() => _day = d);
    widget.onChanged(d);
  }

  void _step(int by) => _pages.animateToPage(_page + by, duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);

  void _toggle() => setState(() {
        _wheels = !_wheels;
        if (!_wheels) {
          _pages.dispose();
          _pages = PageController(initialPage: _page);
        }
      });

  /// The wheels keep the day, or the month's last where it has fewer.
  void _wheel(DateTime m) {
    _page = _pageOf(m);
    final n = DateUtils.getDaysInMonth(m.year, m.month);
    _pick(_clamp(DateTime(m.year, m.month, _day.day > n ? n : _day.day), widget.first, widget.last));
  }

  @override
  Widget build(BuildContext context) {
    final l = MaterialLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme, text = Theme.of(context).textTheme;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: GlassPress(
              onPressed: _toggle,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: [
                    Text(l.formatMonthYear(_month(_page)), style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                    AnimatedRotation(
                      turns: _wheels ? (Directionality.of(context) == TextDirection.rtl ? -0.25 : 0.25) : 0,
                      duration: const Duration(milliseconds: 200),
                      child: Icon(CupertinoIcons.chevron_forward, size: 15, color: scheme.primary),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
        if (!_wheels) ...[
          NativeIconButton(
              tooltip: l.previousMonthTooltip, icon: const Icon(CupertinoIcons.chevron_back, size: 22), onPressed: _page > 0 ? () => _step(-1) : null),
          NativeIconButton(
              tooltip: l.nextMonthTooltip,
              icon: const Icon(CupertinoIcons.chevron_forward, size: 22),
              onPressed: _page < _count - 1 ? () => _step(1) : null),
        ],
      ]),
      SizedBox(
        height: _row * 6 + 24,
        child: _wheels
            ? CupertinoDatePicker(
                mode: CupertinoDatePickerMode.monthYear,
                initialDateTime: _day,
                minimumDate: widget.first,
                maximumDate: widget.last,
                onDateTimeChanged: _wheel,
              )
            : Column(children: [
                SizedBox(
                  height: 24,
                  child: ExcludeSemantics(
                    child: Row(children: [
                      for (var i = 0; i < 7; i++)
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(l.narrowWeekdays[(l.firstDayOfWeekIndex + i) % 7],
                                style: text.labelMedium?.copyWith(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w600)),
                          ),
                        ),
                    ]),
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _pages,
                    itemCount: _count,
                    onPageChanged: (p) => setState(() => _page = p),
                    itemBuilder: (context, p) => _grid(context, _month(p), l),
                  ),
                ),
              ]),
      ),
    ]);
  }

  Widget _grid(BuildContext context, DateTime month, MaterialLocalizations l) {
    final before = DateUtils.firstDayOffset(month.year, month.month, l);
    final days = DateUtils.getDaysInMonth(month.year, month.month);
    return Column(children: [
      for (var w = 0; w * 7 < before + days; w++)
        SizedBox(
          height: _row,
          child: Row(children: [
            for (var i = w * 7 - before + 1; i <= w * 7 - before + 7; i++)
              Expanded(child: i < 1 || i > days ? const SizedBox.shrink() : _cell(context, DateTime(month.year, month.month, i), l)),
          ]),
        ),
    ]);
  }

  Widget _cell(BuildContext context, DateTime d, MaterialLocalizations l) {
    final scheme = Theme.of(context).colorScheme;
    final on = d == _day, today = DateUtils.isSameDay(d, DateTime.now());
    final can = !d.isBefore(widget.first) && !d.isAfter(widget.last);
    return GlassPress(
      onPressed: can ? () => _pick(d) : null,
      label: l.formatFullDate(d),
      selected: on,
      child: Center(
        child: Container(
          width: 40,
          height: 40,
          padding: const EdgeInsets.all(4),
          alignment: Alignment.center,
          decoration: on ? BoxDecoration(shape: BoxShape.circle, color: filledTint(scheme.primary)) : null,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(l.formatDecimal(d.day),
                style: TextStyle(
                    fontSize: 19,
                    fontWeight: on || today ? FontWeight.w700 : FontWeight.w400,
                    color: on ? Colors.white : (today ? scheme.primary : scheme.onSurface))),
          ),
        ),
      ),
    );
  }
}
