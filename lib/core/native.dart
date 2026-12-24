/// The app's controls and modals. On iOS 26 and later each is UIKit's own,
/// drawn in Liquid Glass; elsewhere it's the Material (or Cupertino) widget
/// it's named for, with the same arguments. Screens use these rather than
/// `FilledButton`, `Switch.adaptive`, `showDialog` and so on, so nothing on
/// an iPhone is a drawing of a control.
///
/// UIKit's views can't sit in an `IntrinsicWidth` or `IntrinsicHeight`
/// (an `AlertDialog` has one): dialogs go through [showNativeDialog].
library;

import 'dart:math' as math;

import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'l10n.dart';
import 'theme.dart';

export 'theme.dart' show useNativeControls;

/// SF Symbols for the icons that buttons and menus use. One that isn't here
/// is drawn from its own font.
final _symbols = <IconData, String>{
  Icons.add: 'plus',
  Icons.add_alert: 'bell.badge',
  Icons.add_alert_outlined: 'bell.badge',
  Icons.arrow_back: 'chevron.backward',
  Icons.arrow_downward: 'arrow.down',
  Icons.arrow_forward: 'arrow.forward',
  Icons.arrow_upward: 'arrow.up',
  Icons.article_outlined: 'doc.text',
  Icons.auto_stories: 'book.fill',
  Icons.auto_stories_outlined: 'book',
  Icons.bookmark_add_outlined: 'bookmark',
  Icons.bookmark_outline: 'bookmark',
  Icons.calendar_month: 'calendar',
  Icons.calendar_month_outlined: 'calendar',
  Icons.check: 'checkmark',
  Icons.check_circle: 'checkmark.circle.fill',
  Icons.check_circle_outline: 'checkmark.circle',
  Icons.chevron_left: 'chevron.left',
  Icons.chevron_right: 'chevron.right',
  Icons.chrome_reader_mode: 'text.page.fill',
  Icons.chrome_reader_mode_outlined: 'text.page',
  Icons.close: 'xmark',
  Icons.code: 'chevron.left.forwardslash.chevron.right',
  Icons.copy: 'doc.on.doc',
  Icons.copy_all_outlined: 'doc.on.doc',
  Icons.dashboard_customize_outlined: 'square.grid.2x2',
  Icons.delete_outline: 'trash',
  Icons.done_all: 'checkmark.circle',
  Icons.download: 'arrow.down.circle',
  Icons.edit_location_alt_outlined: 'mappin.and.ellipse',
  Icons.edit_outlined: 'pencil',
  Icons.event: 'calendar',
  Icons.file_download_outlined: 'square.and.arrow.down',
  Icons.file_upload_outlined: 'square.and.arrow.up',
  Icons.font_download_outlined: 'textformat',
  Icons.grid_view: 'square.grid.2x2',
  Icons.help_outline: 'questionmark.circle',
  Icons.info_outline: 'info.circle',
  Icons.link: 'link',
  Icons.menu_book: 'book',
  Icons.menu_book_outlined: 'book',
  Icons.mic: 'mic.fill',
  Icons.mic_none: 'mic',
  Icons.more_vert: 'ellipsis',
  Icons.my_location: 'location',
  Icons.notifications_active_outlined: 'bell.badge',
  Icons.notifications_outlined: 'bell',
  Icons.open_in_full: 'arrow.up.left.and.arrow.down.right',
  Icons.north_east: 'arrow.up.right',
  Icons.open_in_new: 'arrow.up.forward.square',
  Icons.person_outline: 'person',
  Icons.play_arrow: 'play.fill',
  Icons.print: 'printer',
  Icons.refresh: 'arrow.clockwise',
  Icons.remove_circle_outline: 'minus.circle',
  Icons.restart_alt: 'arrow.counterclockwise',
  Icons.search: 'magnifyingglass',
  Icons.settings: 'gearshape',
  Icons.settings_outlined: 'gearshape',
  Icons.short_text: 'text.alignleft',
  Icons.stop: 'stop.fill',
  Icons.subject: 'text.justify',
  Icons.swap_horiz: 'arrow.left.arrow.right',
  Icons.sync: 'arrow.triangle.2.circlepath',
  Icons.system_update: 'arrow.down.app',
  Icons.text_fields: 'textformat.size',
  Icons.today: 'calendar',
  Icons.tune: 'slider.horizontal.3',
  Icons.unfold_less: 'rectangle.compress.vertical',
  Icons.unfold_more: 'rectangle.expand.vertical',
  Icons.upload_file: 'square.and.arrow.up',
  Icons.view_agenda_outlined: 'rectangle.grid.1x2',
  Icons.visibility_off_outlined: 'eye.slash',
  Icons.visibility_outlined: 'eye',
};

CNSymbol? _symbol(IconData? i, double size, Color? color) => switch (_symbols[i]) {
      final name? => CNSymbol(name, size: size, color: color),
      // The colour of an icon drawn from its font comes from here too.
      null => i == null ? null : CNSymbol('', size: size, color: color),
    };

IconData? _custom(IconData? i) => _symbols.containsKey(i) ? null : i;

/// The icon in [w], through a badge or a box around it.
IconData? _iconIn(Widget? w) => switch (w) {
      Icon(:final icon) => icon,
      Badge(:final child) => _iconIn(child),
      _ => null,
    };

/// The colour of a filled button on iOS 26. UIKit writes on it in white
/// whatever colour it's given, so an accent too light for that (each of
/// them, in dark mode) is darkened until white reads on it.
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

enum _Look { filled, tonal, outlined, text }

/// A push button: UIKit's in Liquid Glass on iOS 26, Material's elsewhere.
/// Its label is a [Text]; a button with anything else in it stays Flutter's.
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
    final text = switch (label) { Text(:final data) => data, _ => null };
    if (useNativeControls && text != null) return _native(context, text);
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

  Widget _native(BuildContext context, String text) {
    final scheme = Theme.of(context).colorScheme;
    final filled = _look == _Look.filled;
    final on = filled ? Colors.white : null;
    final size = MediaQuery.textScalerOf(context).scale(_look == _Look.text ? 16 : 17);
    final font = TextStyle(fontSize: size, fontWeight: FontWeight.w600);
    final data = _iconIn(icon);
    return LayoutBuilder(builder: (context, c) {
      // Beside its label: the button's own insets, and the icon.
      final extra = 36.0 + (data == null ? 0 : size + 10);
      final p = TextPainter(
          text: TextSpan(text: text, style: font), textDirection: Directionality.of(context), textAlign: TextAlign.center)
        ..layout(maxWidth: c.hasBoundedWidth ? math.max(40, c.maxWidth - extra) : double.infinity);
      final wraps = p.computeLineMetrics().length > 1;
      final height = math.max(_look == _Look.text ? 40.0 : 46.0, p.height + 20);
      p.dispose();
      return CNButton(
        label: text,
        icon: _symbol(data, size, on),
        customIcon: _custom(data),
        onPressed: onPressed,
        enabled: onPressed != null,
        tint: filled ? filledTint(scheme.primary) : scheme.primary,
        config: CNButtonConfig(
          style: switch (_look) {
            _Look.filled => CNButtonStyle.prominentGlass,
            _Look.tonal || _Look.outlined => CNButtonStyle.glass,
            _Look.text => CNButtonStyle.plain,
          },
          // Full width where the layout stretches it, else its label's.
          shrinkWrap: !c.hasTightWidth && !wraps,
          minHeight: height,
          // A long label (Yiddish, large text) takes more lines, never "…".
          maxLines: wraps ? 4 : 1,
          customIconSize: size,
          imagePadding: 6,
          labelFontSize: size,
          labelFontWeight: FontWeight.w600,
          labelColor: on,
        ),
      );
    });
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
    final size = math.min(iconSize ?? 19, 24.0);
    return CNButton.icon(
      icon: _symbol(data, size, tint),
      customIcon: _custom(data),
      onPressed: onPressed,
      enabled: onPressed != null,
      tint: tint,
      semanticLabel: tooltip,
      config: CNButtonConfig(style: CNButtonStyle.plain, width: 44, minHeight: 44, customIconSize: size),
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

  /// What VoiceOver calls it: a UIKit view can't take the name beside it.
  final String? label;
  const NativeSwitch({super.key, required this.value, required this.onChanged, this.label});

  @override
  Widget build(BuildContext context) => useNativeControls
      ? CNSwitch(
          value: value,
          enabled: onChanged != null,
          onChanged: (v) => onChanged?.call(v),
          color: Theme.of(context).colorScheme.primary,
          semanticLabel: label)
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
      // UIKit's track runs to the view's edges, against any words beside it.
      ? Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: CNSlider(
              value: value.clamp(min, max).toDouble(),
              min: min,
              max: max,
              step: divisions == null ? null : (max - min) / divisions!,
              enabled: onChanged != null,
              onChanged: (v) => onChanged?.call(v),
              color: Theme.of(context).colorScheme.primary,
              semanticLabel: semanticLabel),
        )
      : Slider.adaptive(value: value, min: min, max: max, divisions: divisions, label: label, onChanged: onChanged);
}

/// UIKit's segmented control for [labels].
class NativeSegments extends StatelessWidget {
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;

  /// Its labels' own width, for a row that scrolls.
  final bool shrinkWrap;
  const NativeSegments({super.key, required this.labels, required this.selected, required this.onChanged, this.shrinkWrap = false});

  static double fontSize(BuildContext context) => MediaQuery.textScalerOf(context).scale(14);

  @override
  Widget build(BuildContext context) => CNSegmentedControl(
        labels: labels,
        selectedIndex: selected,
        onValueChanged: onChanged,
        height: math.max(36, fontSize(context) + 20),
        shrinkWrap: shrinkWrap,
        labelFontSize: fontSize(context),
        labelFontWeight: FontWeight.w500,
        selectedLabelFontWeight: FontWeight.w600,
      );
}

/// Picks one of [items] from a menu: UIKit's pop-up button, with [label]
/// before it, on iOS; a dropdown field elsewhere.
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
    final menu = CNPopUpButton<T>(
      items: [for (final (v, text) in items) CNPopUpButtonItem(value: v, label: text)],
      value: value,
      onChanged: onChanged,
      enabled: onChanged != null,
      buttonStyle: CNButtonStyle.glass,
      tint: Theme.of(context).colorScheme.primary,
      height: 40,
      semanticLabel: label,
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
    return CNPopupMenuButton.icon(
      buttonIcon: _symbol(data, 19, color),
      buttonCustomIcon: _custom(data),
      buttonCustomIconColor: color,
      buttonStyle: CNButtonStyle.plain,
      semanticLabel: tooltip ?? MaterialLocalizations.of(context).showMenuTooltip,
      textDirection: Directionality.of(context),
      items: [
        for (final i in items)
          CNPopupMenuItem(
            label: i.label,
            subtitle: i.subtitle,
            icon: _symbols.containsKey(i.icon) ? _symbol(i.icon, 17, null) : null,
            customIcon: _custom(i.icon),
            checked: i.checked ?? false,
            isDestructive: i.destructive,
            enabled: i.onSelected != null,
          ),
      ],
      onSelected: (i) => items[i].onSelected?.call(),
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

/// UIKit's search field in glass, for iOS 26 only ([useNativeControls]).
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
  final _controller = CNSearchBarController();

  /// What the field shows, so that only a change from elsewhere is sent to
  /// it (sending back what was just typed would move the cursor).
  late String _shown = widget.text;

  @override
  void didUpdateWidget(NativeSearchField old) {
    super.didUpdateWidget(old);
    if (widget.text != _shown) {
      _shown = widget.text;
      _controller.setText(_shown);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return CNSearchBar(
      controller: _controller,
      initialText: _shown,
      placeholder: widget.hint,
      expandable: false,
      showCancelButton: false,
      expandedHeight: 48,
      labelFontSize: 17,
      autocorrect: false,
      tint: widget.onDark ? Colors.white : scheme.onSurfaceVariant,
      textColor: widget.onDark ? Colors.white : scheme.onSurface,
      placeholderColor: widget.onDark ? Colors.white.withValues(alpha: 0.88) : scheme.onSurfaceVariant,
      clearButtonSemanticLabel: context.tr('Clear'),
      onChanged: (v) {
        if (v == _shown) return;
        _shown = v;
        widget.onChanged(v);
      },
    );
  }
}

/// Something is loading.
class NativeSpinner extends StatelessWidget {
  const NativeSpinner({super.key});

  @override
  Widget build(BuildContext context) =>
      useNativeControls ? const CNProgressIndicator(style: CNProgressStyle.spinner) : const CircularProgressIndicator.adaptive();
}

/// A bar of progress; [value] null while how much is left isn't known.
class NativeProgressBar extends StatelessWidget {
  final double? value;
  final Color? color;

  /// Off iOS; UIKit's bar has its own.
  final double? minHeight;
  final BorderRadius? borderRadius;
  const NativeProgressBar({super.key, this.value, this.color, this.minHeight, this.borderRadius});

  @override
  Widget build(BuildContext context) => useNativeControls
      ? CNProgressIndicator(value: value, tint: color ?? Theme.of(context).colorScheme.primary)
      : LinearProgressIndicator(value: value, color: color, minHeight: minHeight, borderRadius: borderRadius);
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
    CNToast.show(context: over, message: text, position: CNToastPosition.bottom);
  } else {
    messenger.showSnackBar(SnackBar(content: Text(text)));
  }
}

/// A sheet from the bottom: on iOS 26 a sheet of Liquid Glass with the
/// page showing through, as UIKit's partial sheets are. (UIKit's own sheet
/// can't hold Flutter content; the glass and the controls in it are UIKit's.)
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
    final body = ClipRSuperellipse(
      borderRadius: BorderRadius.circular(_radius),
      child: Material(
        // Enough of the page's colour that text on the glass reads over
        // whatever is behind it.
        color: scheme.surfaceContainerHigh.withValues(alpha: solid ? 1 : 0.78),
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
      ),
    );
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * (full ? 0.92 : 0.6)),
      child: Padding(
        // Off the screen's edges, as a partial sheet sits on iOS 26.
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        child: solid
            ? body
            : LiquidGlassContainer(
                config: const LiquidGlassConfig(shape: CNGlassEffectShape.rect, cornerRadius: _radius),
                child: body,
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

/// Picks a day: UIKit's calendar on iOS, Material's elsewhere.
Future<DateTime?> showNativeDatePicker({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
  String? helpText,
}) {
  if (!useNativeControls) {
    return showDatePicker(context: context, initialDate: initialDate, firstDate: firstDate, lastDate: lastDate, helpText: helpText);
  }
  // Noon, so no time zone's change of clocks moves the day.
  var day = DateTime(initialDate.year, initialDate.month, initialDate.day, 12);
  return showNativeDialog<DateTime>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => NativeDialog(
        title: Text(helpText ?? context.tr('Choose date')),
        content: CNDatePicker(
          value: day,
          minimumDate: firstDate,
          maximumDate: lastDate,
          style: CNDatePickerStyle.inline,
          locale: Localizations.localeOf(context),
          onChanged: (d) => setState(() => day = d),
        ),
        actions: [
          NativeDialogAction(context.tr('Cancel'), onPressed: () => Navigator.pop(context)),
          NativeDialogAction(context.tr('Done'), primary: true, onPressed: () => Navigator.pop(context, DateTime(day.year, day.month, day.day))),
        ],
      ),
    ),
  );
}
