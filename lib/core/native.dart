/// The app's controls and modals. On iOS 26 and later they have the look of
/// UIKit's Liquid Glass; elsewhere each is the Material (or Cupertino) widget
/// it's named for, with the same arguments. Screens use these rather than
/// `FilledButton`, `Switch.adaptive`, `showDialog` and so on.
///
/// What UIKit shows over the page (menus, alerts, action sheets, the date
/// picker's sheet) is UIKit's own. What's in the page is drawn by Flutter:
/// each UIKit view in a page is composited apart from it on every frame, and
/// a dozen of them made scrolling and page transitions stutter. The tab bar
/// (app.dart) is the only one. Don't embed others.
library;

import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:cupertino_native_better/utils/native_context_menu.dart' show showNativeContextMenu;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'l10n.dart';
import 'theme.dart';

export 'theme.dart' show useNativeControls;

/// The SF Symbol for each icon that buttons and menus use: its name, for
/// UIKit's menus, and Flutter's drawing of it. An icon that isn't here is
/// drawn as it is.
final _symbols = <IconData, (String, IconData)>{
  Icons.add: ('plus', CupertinoIcons.plus),
  Icons.add_alert: ('bell.badge', CupertinoIcons.bell),
  Icons.add_alert_outlined: ('bell.badge', CupertinoIcons.bell),
  Icons.arrow_back: ('chevron.backward', CupertinoIcons.back),
  Icons.arrow_downward: ('arrow.down', CupertinoIcons.arrow_down),
  Icons.arrow_forward: ('arrow.forward', CupertinoIcons.arrow_right),
  Icons.arrow_upward: ('arrow.up', CupertinoIcons.arrow_up),
  Icons.article_outlined: ('doc.text', CupertinoIcons.doc_text),
  Icons.auto_stories: ('book.fill', CupertinoIcons.book_fill),
  Icons.auto_stories_outlined: ('book', CupertinoIcons.book),
  Icons.bookmark_add_outlined: ('bookmark', CupertinoIcons.bookmark),
  Icons.bookmark_outline: ('bookmark', CupertinoIcons.bookmark),
  Icons.calendar_month: ('calendar', CupertinoIcons.calendar),
  Icons.calendar_month_outlined: ('calendar', CupertinoIcons.calendar),
  Icons.check: ('checkmark', CupertinoIcons.checkmark),
  Icons.check_circle: ('checkmark.circle.fill', CupertinoIcons.checkmark_circle_fill),
  Icons.check_circle_outline: ('checkmark.circle', CupertinoIcons.checkmark_circle),
  Icons.chevron_left: ('chevron.left', CupertinoIcons.chevron_left),
  Icons.chevron_right: ('chevron.right', CupertinoIcons.chevron_right),
  Icons.chrome_reader_mode: ('text.page.fill', CupertinoIcons.doc_text_fill),
  Icons.chrome_reader_mode_outlined: ('text.page', CupertinoIcons.doc_plaintext),
  Icons.close: ('xmark', CupertinoIcons.xmark),
  Icons.code: ('chevron.left.forwardslash.chevron.right', CupertinoIcons.chevron_left_slash_chevron_right),
  Icons.copy: ('doc.on.doc', CupertinoIcons.doc_on_doc),
  Icons.copy_all_outlined: ('doc.on.doc', CupertinoIcons.doc_on_doc),
  Icons.dashboard_customize_outlined: ('square.grid.2x2', CupertinoIcons.square_grid_2x2),
  Icons.delete_outline: ('trash', CupertinoIcons.trash),
  Icons.done_all: ('checkmark.circle', CupertinoIcons.checkmark_circle),
  Icons.download: ('arrow.down.circle', CupertinoIcons.arrow_down_circle),
  Icons.edit_location_alt_outlined: ('mappin.and.ellipse', CupertinoIcons.map_pin_ellipse),
  Icons.edit_outlined: ('pencil', CupertinoIcons.pencil),
  Icons.event: ('calendar', CupertinoIcons.calendar),
  Icons.file_download_outlined: ('square.and.arrow.down', CupertinoIcons.square_arrow_down),
  Icons.file_upload_outlined: ('square.and.arrow.up', CupertinoIcons.square_arrow_up),
  Icons.font_download_outlined: ('textformat', CupertinoIcons.textformat),
  Icons.grid_view: ('square.grid.2x2', CupertinoIcons.square_grid_2x2),
  Icons.help_outline: ('questionmark.circle', CupertinoIcons.question_circle),
  Icons.info_outline: ('info.circle', CupertinoIcons.info_circle),
  Icons.link: ('link', CupertinoIcons.link),
  Icons.menu_book: ('book', CupertinoIcons.book),
  Icons.menu_book_outlined: ('book', CupertinoIcons.book),
  Icons.mic: ('mic.fill', CupertinoIcons.mic_fill),
  Icons.mic_none: ('mic', CupertinoIcons.mic),
  Icons.more_vert: ('ellipsis', CupertinoIcons.ellipsis),
  Icons.my_location: ('location', CupertinoIcons.location),
  Icons.notifications_active_outlined: ('bell.badge', CupertinoIcons.bell),
  Icons.notifications_outlined: ('bell', CupertinoIcons.bell),
  Icons.open_in_full: ('arrow.up.left.and.arrow.down.right', CupertinoIcons.arrow_up_left_arrow_down_right),
  Icons.north_east: ('arrow.up.right', CupertinoIcons.arrow_up_right),
  Icons.open_in_new: ('arrow.up.forward.square', CupertinoIcons.arrow_up_right_square),
  Icons.person_outline: ('person', CupertinoIcons.person),
  Icons.play_arrow: ('play.fill', CupertinoIcons.play_fill),
  Icons.print: ('printer', CupertinoIcons.printer),
  Icons.refresh: ('arrow.clockwise', CupertinoIcons.arrow_clockwise),
  Icons.remove_circle_outline: ('minus.circle', CupertinoIcons.minus_circle),
  Icons.restart_alt: ('arrow.counterclockwise', CupertinoIcons.arrow_counterclockwise),
  Icons.search: ('magnifyingglass', CupertinoIcons.search),
  Icons.settings: ('gearshape', CupertinoIcons.gear_alt),
  Icons.settings_outlined: ('gearshape', CupertinoIcons.gear_alt),
  Icons.short_text: ('text.alignleft', CupertinoIcons.text_alignleft),
  Icons.stop: ('stop.fill', CupertinoIcons.stop_fill),
  Icons.subject: ('text.justify', CupertinoIcons.text_justify),
  Icons.swap_horiz: ('arrow.left.arrow.right', CupertinoIcons.arrow_right_arrow_left),
  Icons.sync: ('arrow.triangle.2.circlepath', CupertinoIcons.arrow_2_circlepath),
  Icons.system_update: ('arrow.down.app', CupertinoIcons.square_arrow_down),
  Icons.text_fields: ('textformat.size', CupertinoIcons.textformat_size),
  Icons.today: ('calendar', CupertinoIcons.calendar),
  Icons.tune: ('slider.horizontal.3', CupertinoIcons.slider_horizontal_3),
  Icons.unfold_less: ('rectangle.compress.vertical', CupertinoIcons.rectangle_compress_vertical),
  Icons.unfold_more: ('rectangle.expand.vertical', CupertinoIcons.rectangle_expand_vertical),
  Icons.upload_file: ('square.and.arrow.up', CupertinoIcons.square_arrow_up),
  Icons.view_agenda_outlined: ('rectangle.grid.1x2', CupertinoIcons.rectangle_grid_1x2),
  Icons.visibility_off_outlined: ('eye.slash', CupertinoIcons.eye_slash),
  Icons.visibility_outlined: ('eye', CupertinoIcons.eye),
};

IconData _drawn(IconData i) => _symbols[i]?.$2 ?? i;

/// The icon in [w], through a badge or a box around it.
IconData? _iconIn(Widget? w) => switch (w) {
      Icon(:final icon) => icon,
      Badge(:final child) => _iconIn(child),
      _ => null,
    };

/// The colour of a filled button on iOS 26, which has white words: an accent
/// too light for that (each of them, in dark mode) is darkened until they
/// read on it.
Color filledTint(Color accent) {
  var c = HSLColor.fromColor(accent);
  while (1.05 / (c.toColor().computeLuminance() + 0.05) < 4.6 && c.lightness > 0) {
    c = c.withLightness(math.max(0, c.lightness - 0.01));
  }
  return c.toColor();
}

/// The outline of a text field that has one: none on iOS 26, where a field
/// is filled (see the theme).
InputBorder? get fieldOutline => useNativeControls ? null : const OutlineInputBorder();

/// Answers a touch as UIKit's glass does: it swells a little and dims.
class _Press extends StatefulWidget {
  final VoidCallback? onPressed;
  final String? label;
  final bool? selected;
  final Widget child;
  const _Press({required this.onPressed, this.label, this.selected, required this.child});

  @override
  State<_Press> createState() => _PressState();
}

class _PressState extends State<_Press> {
  bool _down = false;

  void _set(bool v) {
    if (mounted && v != _down) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final on = widget.onPressed != null;
    return Semantics(
      button: true,
      enabled: on,
      selected: widget.selected,
      label: widget.label,
      excludeSemantics: widget.label != null,
      onTap: widget.onPressed,
      child: FocusableActionDetector(
        enabled: on,
        mouseCursor: on ? SystemMouseCursors.click : MouseCursor.defer,
        actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => widget.onPressed?.call())},
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapDown: on ? (_) => _set(true) : null,
          onTapUp: on ? (_) => _set(false) : null,
          onTapCancel: on ? () => _set(false) : null,
          onTap: widget.onPressed,
          child: AnimatedScale(
            scale: _down ? 1.04 : 1,
            duration: Duration(milliseconds: _down ? 90 : 220),
            curve: Curves.easeOut,
            child: AnimatedOpacity(
              opacity: !on ? 0.4 : (_down ? 0.65 : 1),
              duration: Duration(milliseconds: _down ? 60 : 220),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

/// A piece of glass that sits on a page: a light fill with a bright edge.
/// It has no blur of its own, so a page can have many.
ShapeDecoration glassPiece(BuildContext context, {ShapeBorder? shape, Color? fill}) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  final side = BorderSide(color: (dark ? Colors.white : Colors.black).withValues(alpha: dark ? 0.16 : 0.08), width: 0.7);
  return ShapeDecoration(
    shape: shape ?? StadiumBorder(side: fill == null ? side : BorderSide.none),
    color: fill ?? (dark ? Colors.white.withValues(alpha: 0.11) : Colors.black.withValues(alpha: 0.055)),
  );
}

enum _Look { filled, tonal, outlined, text }

/// A push button: a capsule of glass on iOS 26, Material's elsewhere.
class NativeButton extends StatelessWidget {
  final _Look _look;
  final VoidCallback? onPressed;
  final Widget label;
  final Widget? icon;
  final ButtonStyle? style;

  const NativeButton.filled({super.key, required this.onPressed, required Widget child, this.style})
      : _look = _Look.filled, label = child, icon = null;
  const NativeButton.tonal({super.key, required this.onPressed, required Widget child, this.style})
      : _look = _Look.tonal, label = child, icon = null;
  const NativeButton.outlined({super.key, required this.onPressed, required Widget child, this.style})
      : _look = _Look.outlined, label = child, icon = null;
  const NativeButton.text({super.key, required this.onPressed, required Widget child, this.style})
      : _look = _Look.text, label = child, icon = null;
  const NativeButton.filledIcon({super.key, required this.onPressed, required this.icon, required this.label, this.style}) : _look = _Look.filled;
  const NativeButton.tonalIcon({super.key, required this.onPressed, required this.icon, required this.label, this.style}) : _look = _Look.tonal;
  const NativeButton.outlinedIcon({super.key, required this.onPressed, required this.icon, required this.label, this.style}) : _look = _Look.outlined;
  const NativeButton.textIcon({super.key, required this.onPressed, required this.icon, required this.label, this.style}) : _look = _Look.text;

  @override
  Widget build(BuildContext context) {
    if (useNativeControls) return _native(context);
    final i = icon;
    return switch (_look) {
      _Look.filled when i != null => FilledButton.icon(onPressed: onPressed, icon: i, label: label, style: style),
      _Look.filled => FilledButton(onPressed: onPressed, style: style, child: label),
      _Look.tonal when i != null => FilledButton.tonalIcon(onPressed: onPressed, icon: i, label: label, style: style),
      _Look.tonal => FilledButton.tonal(onPressed: onPressed, style: style, child: label),
      _Look.outlined when i != null => OutlinedButton.icon(onPressed: onPressed, icon: i, label: label, style: style),
      _Look.outlined => OutlinedButton(onPressed: onPressed, style: style, child: label),
      _Look.text when i != null => TextButton.icon(onPressed: onPressed, icon: i, label: label, style: style),
      _Look.text => TextButton(onPressed: onPressed, style: style, child: label),
    };
  }

  Widget _native(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final filled = _look == _Look.filled, bare = _look == _Look.text;
    final color = filled ? Colors.white : scheme.primary;
    final data = _iconIn(icon);
    final size = bare ? 16.0 : 17.0;
    return _Press(
      onPressed: onPressed,
      child: DecoratedBox(
        decoration: bare ? const BoxDecoration() : glassPiece(context, fill: filled ? filledTint(scheme.primary) : null),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: bare ? 40 : 46, minWidth: 44),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: bare ? 10 : 18, vertical: 8),
            child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
              if (icon != null) ...[
                data == null ? icon! : Icon(_drawn(data), size: MediaQuery.textScalerOf(context).scale(size + 1), color: color),
                const SizedBox(width: 7),
              ],
              // A long label (Yiddish, large text) takes more lines, never "…".
              Flexible(
                child: DefaultTextStyle.merge(
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge!.copyWith(fontSize: size, fontWeight: FontWeight.w600, color: color, height: 1.2),
                  child: label,
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// A button that's only an icon. [tooltip] names it to VoiceOver.
class NativeIconButton extends StatelessWidget {
  final String? tooltip;
  final Widget icon;
  final Widget? selectedIcon;
  final bool? isSelected;
  final VoidCallback? onPressed;
  final Color? color;
  final double? iconSize;
  final ButtonStyle? style;
  final VisualDensity? visualDensity;
  const NativeIconButton(
      {super.key, this.tooltip, required this.icon, this.selectedIcon, this.isSelected, required this.onPressed, this.color, this.iconSize, this.style, this.visualDensity});

  @override
  Widget build(BuildContext context) {
    final shown = isSelected == true ? selectedIcon ?? icon : icon;
    final data = _iconIn(shown);
    if (!useNativeControls || data == null) {
      return IconButton(
          tooltip: tooltip, icon: icon, selectedIcon: selectedIcon, isSelected: isSelected, onPressed: onPressed,
          color: color, iconSize: iconSize, style: style, visualDensity: visualDensity);
    }
    final theme = Theme.of(context);
    // A badge (a picked date), or a tool that's on, takes the accent.
    final marked = isSelected == true || (shown is Badge && shown.isLabelVisible);
    final tint = color ?? (shown is Icon ? shown.color : null) ?? (marked ? theme.colorScheme.primary : IconTheme.of(context).color ?? theme.colorScheme.onSurface);
    final size = math.min(iconSize ?? 21, 24.0);
    final glyph = Icon(_drawn(data), size: size, color: tint);
    return _Press(
      onPressed: onPressed,
      label: tooltip,
      selected: isSelected,
      child: SizedBox.square(
        dimension: 44,
        child: Center(
          child: switch (shown) {
            Badge(isLabelVisible: true, :final label) => Badge(label: label, child: glyph),
            _ => glyph,
          },
        ),
      ),
    );
  }
}

/// The page's one floating action.
class NativeFab extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  /// Only the icon shows off iOS (the label is its tooltip).
  final bool iconOnly;
  const NativeFab({super.key, required this.label, required this.icon, required this.onPressed, this.iconOnly = false});

  @override
  Widget build(BuildContext context) {
    if (useNativeControls) return NativeButton.filledIcon(onPressed: onPressed, icon: Icon(icon), label: Text(label));
    return iconOnly
        ? FloatingActionButton(tooltip: label, onPressed: onPressed, child: Icon(icon))
        : FloatingActionButton.extended(onPressed: onPressed, icon: Icon(icon), label: Text(label));
  }
}

class NativeSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;

  /// What VoiceOver calls it.
  final String? label;
  const NativeSwitch({super.key, required this.value, required this.onChanged, this.label});

  @override
  Widget build(BuildContext context) => useNativeControls
      ? Semantics(
          label: label,
          child: CupertinoSwitch(value: value, onChanged: onChanged, activeTrackColor: Theme.of(context).colorScheme.primary),
        )
      : Switch.adaptive(value: value, onChanged: onChanged);
}

String? _textOf(Widget? w) => switch (w) { Text(:final data) => data, _ => null };

/// A row with a switch at its end. On iOS 26 only the switch is tapped, as
/// in the system's Settings.
class NativeSwitchTile extends StatelessWidget {
  final Widget title;
  final Widget? subtitle;
  final Widget? secondary;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final EdgeInsetsGeometry? contentPadding;
  const NativeSwitchTile({super.key, required this.title, this.subtitle, this.secondary, required this.value, required this.onChanged, this.contentPadding});

  @override
  Widget build(BuildContext context) => useNativeControls
      ? ListTile(
          contentPadding: contentPadding,
          leading: secondary,
          title: title,
          subtitle: subtitle,
          trailing: NativeSwitch(value: value, onChanged: onChanged, label: _textOf(title)),
        )
      : SwitchListTile.adaptive(
          contentPadding: contentPadding, title: title, subtitle: subtitle, secondary: secondary, value: value, onChanged: onChanged);
}

/// A row that's chosen or not: a checkmark at its end on iOS, as UIKit's
/// tables have, a checkbox elsewhere.
class NativeCheckTile extends StatelessWidget {
  final Widget title;
  final Widget? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final EdgeInsetsGeometry? contentPadding;
  const NativeCheckTile({super.key, required this.title, this.subtitle, required this.value, required this.onChanged, this.contentPadding});

  @override
  Widget build(BuildContext context) => useNativeControls
      ? Semantics(
          checked: value,
          child: ListTile(
            enabled: onChanged != null,
            contentPadding: contentPadding,
            title: title,
            subtitle: subtitle,
            trailing: value ? Icon(CupertinoIcons.checkmark, size: 20, color: Theme.of(context).colorScheme.primary) : const SizedBox(width: 20),
            onTap: onChanged == null ? null : () => onChanged!(!value),
          ),
        )
      : CheckboxListTile(
          contentPadding: contentPadding,
          title: title,
          subtitle: subtitle,
          value: value,
          onChanged: onChanged == null ? null : (v) => onChanged!(v ?? false));
}

class NativeSlider extends StatelessWidget {
  final double value;
  final double min;
  final double max;
  final int? divisions;

  /// The value in words, shown while it's dragged (not on iOS).
  final String? label;

  /// What it sets, for VoiceOver.
  final String? semanticLabel;
  final ValueChanged<double>? onChanged;
  const NativeSlider(
      {super.key, required this.value, this.min = 0, this.max = 1, this.divisions, this.label, this.semanticLabel, required this.onChanged});

  @override
  Widget build(BuildContext context) => useNativeControls
      ? Semantics(
          label: semanticLabel,
          child: SizedBox(
            width: double.infinity,
            child: CupertinoSlider(
                value: value.clamp(min, max).toDouble(),
                min: min,
                max: max,
                divisions: divisions,
                activeColor: Theme.of(context).colorScheme.primary,
                onChanged: onChanged),
          ),
        )
      : Slider.adaptive(value: value, min: min, max: max, divisions: divisions, label: label, onChanged: onChanged);
}

/// A segmented control for [labels]; [selected] is -1 for none.
class NativeSegments extends StatelessWidget {
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;
  const NativeSegments({super.key, required this.labels, required this.selected, required this.onChanged});

  static double fontSize(BuildContext context) => MediaQuery.textScalerOf(context).scale(14);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: double.infinity,
      child: CupertinoSlidingSegmentedControl<int>(
        groupValue: selected < 0 ? null : selected,
        thumbColor: theme.brightness == Brightness.dark ? Colors.white.withValues(alpha: 0.24) : Colors.white,
        onValueChanged: (i) {
          if (i != null) onChanged(i);
        },
        children: {
          for (final (i, l) in labels.indexed)
            i: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(l,
                    maxLines: 1,
                    style: theme.textTheme.bodyMedium!
                        .copyWith(fontSize: 14, fontWeight: i == selected ? FontWeight.w600 : FontWeight.w500, color: theme.colorScheme.onSurface)),
              ),
            ),
        },
      ),
    );
  }
}

/// UIKit's own menu, opened from the control [context] is in; null when it
/// was closed without a choice.
Future<int?> _openMenu(BuildContext context, List<CNPopupMenuItem> items) async {
  final box = context.findRenderObject()! as RenderBox;
  final path = await showNativeContextMenu(context, items: items, globalPosition: box.localToGlobal(box.size.center(Offset.zero)));
  return path?.firstOrNull;
}

/// Picks one of [items] from UIKit's menu, on a button with [label] before
/// it, on iOS; a dropdown field elsewhere.
class NativeDropdown<T> extends StatelessWidget {
  final String? label;
  final T value;
  final List<(T, String)> items;
  final ValueChanged<T>? onChanged;

  /// An outline around the field (not on iOS).
  final bool outlined;

  /// In the middle of the row, without a [label] (iOS).
  final bool center;
  const NativeDropdown({super.key, this.label, required this.value, required this.items, required this.onChanged, this.outlined = false, this.center = false});

  @override
  Widget build(BuildContext context) {
    if (!useNativeControls) {
      return DropdownButtonFormField<T>(
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: label, border: outlined ? const OutlineInputBorder() : null),
        items: [for (final (v, text) in items) DropdownMenuItem(value: v, child: Text(text, overflow: TextOverflow.ellipsis))],
        onChanged: onChanged == null ? null : (v) => onChanged!(v as T),
      );
    }
    final scheme = Theme.of(context).colorScheme;
    final shown = items.where((i) => i.$1 == value).firstOrNull?.$2 ?? '';
    final menu = Builder(
      builder: (context) => _Press(
        label: [?label, shown].join(', '),
        onPressed: onChanged == null
            ? null
            : () async {
                final i = await _openMenu(context, [for (final (v, text) in items) CNPopupMenuItem(label: text, checked: v == value)]);
                if (i != null && i < items.length) onChanged!(items[i].$1);
              },
        child: DecoratedBox(
          decoration: glassPiece(context),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(child: Text(shown, style: Theme.of(context).textTheme.bodyLarge!.copyWith(color: scheme.primary, fontWeight: FontWeight.w500))),
                const SizedBox(width: 6),
                Icon(CupertinoIcons.chevron_up_chevron_down, size: 13, color: scheme.primary),
              ]),
            ),
          ),
        ),
      ),
    );
    if (label == null) return Align(alignment: center ? Alignment.center : AlignmentDirectional.centerStart, heightFactor: 1, child: menu);
    // The menu goes under its name where the two don't fit on a line.
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, runSpacing: 4, children: [
          Text(label!, style: Theme.of(context).textTheme.bodyLarge),
          menu,
        ]),
      ),
    );
  }
}

/// One action of a [NativeMenuButton].
class NativeMenuAction {
  final String label;
  final String? subtitle;
  final IconData? icon;

  /// A choice, and whether it's the one made; null for a plain action.
  final bool? checked;
  final bool destructive;
  final VoidCallback? onSelected;
  const NativeMenuAction(this.label, {this.subtitle, this.icon, this.checked, this.destructive = false, required this.onSelected});
}

/// An icon that opens a menu.
class NativeMenuButton extends StatelessWidget {
  final String? tooltip;

  /// The platform's "more" dots without one.
  final IconData? icon;
  final List<NativeMenuAction> items;
  const NativeMenuButton({super.key, this.tooltip, this.icon, required this.items});

  @override
  Widget build(BuildContext context) {
    if (!useNativeControls) {
      return PopupMenuButton<VoidCallback>(
        tooltip: tooltip,
        icon: icon == null ? null : Icon(icon),
        initialValue: items.where((i) => i.checked == true).firstOrNull?.onSelected,
        onSelected: (f) => f(),
        itemBuilder: (_) => [
          for (final i in items)
            if (i.checked != null)
              CheckedPopupMenuItem(
                  value: i.onSelected,
                  checked: i.checked!,
                  child: ListTile(contentPadding: EdgeInsets.zero, title: Text(i.label), subtitle: i.subtitle == null ? null : Text(i.subtitle!)))
            else
              PopupMenuItem(
                  value: i.onSelected,
                  enabled: i.onSelected != null,
                  child: i.icon == null
                      ? Text(i.label)
                      : ListTile(leading: Icon(i.icon), title: Text(i.label), subtitle: i.subtitle == null ? null : Text(i.subtitle!))),
        ],
      );
    }
    final data = icon ?? Icons.more_vert;
    final color = IconTheme.of(context).color ?? Theme.of(context).colorScheme.onSurface;
    return Builder(
      builder: (context) => _Press(
        label: tooltip ?? MaterialLocalizations.of(context).showMenuTooltip,
        onPressed: () async {
          final i = await _openMenu(context, [
            for (final i in items)
              CNPopupMenuItem(
                label: i.label,
                subtitle: i.subtitle,
                icon: switch (_symbols[i.icon]) { (final name, _) => CNSymbol(name, size: 17), _ => null },
                customIcon: _symbols.containsKey(i.icon) ? null : i.icon,
                checked: i.checked ?? false,
                isDestructive: i.destructive,
                enabled: i.onSelected != null,
              ),
          ]);
          if (i != null && i < items.length) items[i].onSelected?.call();
        },
        child: SizedBox.square(dimension: 44, child: Icon(_drawn(data), size: 21, color: color)),
      ),
    );
  }
}

/// A small button that does or opens something: a chip off iOS.
class NativeChip extends StatelessWidget {
  final String label;
  final IconData? icon;
  final double iconSize;
  final VoidCallback? onPressed;
  const NativeChip({super.key, required this.label, this.icon, this.iconSize = 18, required this.onPressed});

  @override
  Widget build(BuildContext context) => !useNativeControls
      ? ActionChip(avatar: icon == null ? null : Icon(icon, size: iconSize), label: Text(label), onPressed: onPressed)
      : icon == null
          ? NativeButton.tonal(onPressed: onPressed, child: Text(label))
          : NativeButton.tonalIcon(onPressed: onPressed, icon: Icon(icon), label: Text(label));
}

/// Whether a row of a list is included: the check circle of UIKit's lists
/// on iOS (it has no checkbox), a checkbox elsewhere.
class NativeCheck extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;
  const NativeCheck({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    if (!useNativeControls) return Checkbox(value: value, onChanged: onChanged == null ? null : (v) => onChanged!(v ?? false));
    final theme = Theme.of(context);
    return Semantics(
      checked: value,
      enabled: onChanged != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: SizedBox.square(
          dimension: 44,
          child: Icon(value ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.circle,
              size: 26, color: onChanged == null ? theme.disabledColor : (value ? theme.colorScheme.primary : theme.colorScheme.outline)),
        ),
      ),
    );
  }
}

/// A search field in glass, for iOS 26 only ([useNativeControls]).
/// [text] is what's searched for, kept by the page above.
class NativeSearchField extends StatefulWidget {
  final String text;
  final String hint;
  final ValueChanged<String> onChanged;

  /// Over a dark picture: white.
  final bool onDark;
  const NativeSearchField({super.key, required this.text, required this.hint, required this.onChanged, this.onDark = false});

  @override
  State<NativeSearchField> createState() => _NativeSearchFieldState();
}

class _NativeSearchFieldState extends State<NativeSearchField> {
  late final _controller = TextEditingController(text: widget.text);

  @override
  void didUpdateWidget(NativeSearchField old) {
    super.didUpdateWidget(old);
    // Only a change from elsewhere: setting what was just typed would move
    // the cursor.
    if (widget.text != _controller.text) _controller.text = widget.text;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final quiet = widget.onDark ? Colors.white.withValues(alpha: 0.88) : scheme.onSurfaceVariant;
    final style = theme.textTheme.bodyLarge!;
    return CupertinoSearchTextField(
      controller: _controller,
      placeholder: widget.hint,
      autocorrect: false,
      padding: const EdgeInsetsDirectional.fromSTEB(8, 12, 8, 12),
      prefixInsets: const EdgeInsetsDirectional.only(start: 14),
      suffixInsets: const EdgeInsetsDirectional.only(end: 12),
      itemColor: quiet,
      style: style.copyWith(color: widget.onDark ? Colors.white : scheme.onSurface),
      placeholderStyle: style.copyWith(color: quiet),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(100),
        color: widget.onDark ? Colors.white.withValues(alpha: 0.2) : scheme.onSurface.withValues(alpha: theme.brightness == Brightness.dark ? 0.12 : 0.06),
      ),
      onChanged: widget.onChanged,
      onSuffixTap: () {
        _controller.clear();
        widget.onChanged('');
      },
    );
  }
}

/// Something is loading.
class NativeSpinner extends StatelessWidget {
  const NativeSpinner({super.key});

  @override
  Widget build(BuildContext context) =>
      useNativeControls ? const CupertinoActivityIndicator(radius: 12) : const CircularProgressIndicator.adaptive();
}

/// A bar of progress; [value] null while how much is left isn't known.
class NativeProgressBar extends StatelessWidget {
  final double? value;
  final Color? color;

  final double? minHeight;
  final BorderRadius? borderRadius;
  const NativeProgressBar({super.key, this.value, this.color, this.minHeight, this.borderRadius});

  @override
  Widget build(BuildContext context) => LinearProgressIndicator(
      value: value,
      color: color,
      minHeight: minHeight ?? (useNativeControls ? 6 : null),
      borderRadius: borderRadius ?? (useNativeControls ? BorderRadius.circular(3) : null));
}

/// Tabs under a page's title, for the [DefaultTabController] above.
class NativeTabBar extends StatelessWidget implements PreferredSizeWidget {
  final List<String> tabs;
  final bool scrollable;
  const NativeTabBar({super.key, required this.tabs, this.scrollable = false});

  @override
  Size get preferredSize => const Size.fromHeight(kTextTabBarHeight);

  @override
  Widget build(BuildContext context) {
    if (!useNativeControls) {
      return TabBar(
          isScrollable: scrollable,
          tabAlignment: scrollable ? TabAlignment.start : null,
          tabs: [for (final t in tabs) Tab(text: t)]);
    }
    // The bar's height is set, so its words stop growing where they fill it.
    return MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: Builder(builder: _bar));
  }

  Widget _bar(BuildContext context) {
    final c = DefaultTabController.of(context);
    final font = TextStyle(fontSize: NativeSegments.fontSize(context), fontWeight: FontWeight.w600);
    return SizedBox(
      height: kTextTabBarHeight,
      child: LayoutBuilder(builder: (context, box) {
        final widest = tabs.fold(0.0, (w, t) {
          final p = TextPainter(text: TextSpan(text: t, style: font), textDirection: Directionality.of(context))..layout();
          final width = math.max(w, p.width);
          p.dispose();
          return width;
        });
        final fits = (widest + 24) * tabs.length <= box.maxWidth - 32;
        final bar = ListenableBuilder(
          listenable: c,
          builder: (context, _) => NativeSegments(labels: tabs, selected: c.index, onChanged: c.animateTo),
        );
        if (fits) return Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 6), child: bar);
        // More than fits: the bar keeps its words whole and scrolls.
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
          child: SizedBox(width: (widest + 36) * tabs.length, child: bar),
        );
      }),
    );
  }
}

/// A word that something was done: a glass capsule on iOS, a snack bar
/// elsewhere.
void showNotice(BuildContext context, String text) => showNoticeOn(ScaffoldMessenger.of(context), Navigator.of(context, rootNavigator: true), text);

/// [showNotice] for after [context]'s page has closed: the two are taken
/// from it before.
void showNoticeOn(ScaffoldMessengerState messenger, NavigatorState navigator, String text) {
  final over = navigator.overlay?.context;
  if (useNativeControls && over != null && over.mounted) {
    CNToast.show(context: over, message: text, position: CNToastPosition.bottom, useGlassEffect: false);
  } else {
    messenger.showSnackBar(SnackBar(content: Text(text)));
  }
}

/// A sheet from the bottom: on iOS 26 a sheet of Liquid Glass with the
/// page showing through, as UIKit's partial sheets are.
/// [controllers] are the sheet's own, disposed once it's gone: not when this
/// returns, while its fields are still on their way off the screen.
Future<T?> showNativeSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  List<ChangeNotifier> controllers = const [],
  bool isScrollControlled = false,
  bool useRootNavigator = false,
  bool? showDragHandle,
}) =>
    useNativeControls
        ? showModalBottomSheet<T>(
            context: context,
            isScrollControlled: true,
            useRootNavigator: useRootNavigator,
            useSafeArea: true,
            showDragHandle: false,
            backgroundColor: Colors.transparent,
            elevation: 0,
            builder: (ctx) => _GlassSheet(full: isScrollControlled, child: _Owner(controllers: controllers, builder: builder)),
          )
        : showModalBottomSheet<T>(
            context: context,
            isScrollControlled: isScrollControlled,
            useRootNavigator: useRootNavigator,
            showDragHandle: showDragHandle,
            builder: (_) => _Owner(controllers: controllers, builder: builder),
          );

/// Disposes a modal's [controllers] when its page is taken down.
class _Owner extends StatefulWidget {
  final List<ChangeNotifier> controllers;
  final WidgetBuilder builder;
  const _Owner({required this.controllers, required this.builder});

  @override
  State<_Owner> createState() => _OwnerState();
}

class _OwnerState extends State<_Owner> {
  @override
  void dispose() {
    for (final c in widget.controllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

class _GlassSheet extends StatelessWidget {
  final bool full;
  final Widget child;
  const _GlassSheet({required this.full, required this.child});

  static const _radius = 34.0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final solid = MediaQuery.highContrastOf(context);
    final body = Material(
        // Enough of the page's colour that text on the glass reads over
        // whatever is behind it.
        color: scheme.surfaceContainerHigh.withValues(alpha: solid ? 1 : 0.82),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Semantics(
            label: MaterialLocalizations.of(context).modalBarrierDismissLabel,
            button: true,
            onTap: () => Navigator.maybePop(context),
            child: Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 12),
              child: Container(
                  width: 36, height: 5, decoration: ShapeDecoration(shape: const StadiumBorder(), color: scheme.onSurface.withValues(alpha: 0.28))),
            ),
          ),
          Flexible(child: child),
        ]),
    );
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * (full ? 0.92 : 0.6)),
      child: Padding(
        // Off the screen's edges, as a partial sheet sits on iOS 26.
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        child: ClipRSuperellipse(
          borderRadius: BorderRadius.circular(_radius),
          child: solid ? body : BackdropFilter(filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24), child: body),
        ),
      ),
    );
  }
}

/// A button of a [NativeDialog].
class NativeDialogAction {
  final String label;
  final VoidCallback? onPressed;

  /// The one that does what the dialog is for.
  final bool primary;
  const NativeDialogAction(this.label, {required this.onPressed, this.primary = false});
}

/// A dialog with a form or more than a few words in it, for
/// [showNativeDialog]: a glass sheet with its buttons along the top on iOS,
/// an [AlertDialog] elsewhere. A question in words is [showAdaptiveConfirm].
class NativeDialog extends StatelessWidget {
  final Widget title;
  final Widget content;
  final List<NativeDialogAction> actions;
  const NativeDialog({super.key, required this.title, required this.content, required this.actions});

  @override
  Widget build(BuildContext context) {
    if (!useNativeControls) {
      return AlertDialog(title: title, content: content, actions: [
        for (final a in actions)
          a.primary && actions.length > 1
              ? FilledButton(onPressed: a.onPressed, child: Text(a.label))
              : TextButton(onPressed: a.onPressed, child: Text(a.label)),
      ]);
    }
    Widget button(NativeDialogAction a) => a.primary
        ? NativeButton.filled(onPressed: a.onPressed, child: Text(a.label))
        : NativeButton.tonal(onPressed: a.onPressed, child: Text(a.label));
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: DefaultTextStyle.merge(style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center, child: title),
          ),
          Flexible(child: SingleChildScrollView(padding: const EdgeInsets.symmetric(horizontal: 20), child: content)),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Wrap(alignment: WrapAlignment.spaceBetween, spacing: 8, runSpacing: 8, children: [for (final a in actions) button(a)]),
          ),
        ]),
      ),
    );
  }
}

/// Shows a [NativeDialog], which [builder] makes (in a [StatefulBuilder]
/// where it changes). [controllers] as in [showNativeSheet].
Future<T?> showNativeDialog<T>({required BuildContext context, required WidgetBuilder builder, List<ChangeNotifier> controllers = const []}) =>
    useNativeControls
        ? showNativeSheet<T>(context: context, isScrollControlled: true, useRootNavigator: true, controllers: controllers, builder: builder)
        : showDialog<T>(context: context, builder: (_) => _Owner(controllers: controllers, builder: builder));

/// Picks a day: UIKit's calendar in its own sheet on iOS 26
/// (ios/Runner/IntegrationBridge.swift), Material's elsewhere.
Future<DateTime?> showNativeDatePicker({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
  String? helpText,
}) async {
  if (useNativeControls) {
    final theme = Theme.of(context);
    FocusManager.instance.primaryFocus?.unfocus();
    try {
      final d = await const MethodChannel('amud/date_picker').invokeMethod<String>('show', {
        // Days, not moments: no time zone or change of clocks moves them.
        'day': _dayText(initialDate),
        'first': _dayText(firstDate),
        'last': _dayText(lastDate),
        'title': helpText ?? context.tr('Choose date'),
        'cancel': context.tr('Cancel'),
        'done': context.tr('Done'),
        'locale': Localizations.localeOf(context).toLanguageTag(),
        'dark': theme.brightness == Brightness.dark,
        // UIKit fills Done with it, under white words.
        'tint': filledTint(theme.colorScheme.primary).toARGB32(),
      });
      return d == null ? null : DateTime.parse(d);
    } on MissingPluginException catch (_) {
      // A test: Material's.
    } on PlatformException catch (_) {}
    if (!context.mounted) return null;
  }
  return showDatePicker(context: context, initialDate: initialDate, firstDate: firstDate, lastDate: lastDate, helpText: helpText);
}

String _dayText(DateTime d) => '${'${d.year}'.padLeft(4, '0')}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';
