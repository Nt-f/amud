import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// A button of [NativeEditMenu].
typedef NativeMenuItem = ({String title, VoidCallback onPressed});

/// iOS's own edit menu (UIEditMenuInteraction: Liquid Glass on iOS 26) for
/// selected text that isn't in a text field.
///
/// Flutter's [SystemContextMenu] shows only for a field with a text-input
/// connection (flutter#143033), never for a read-only [SelectionArea] like the
/// reader's, so this asks the Runner to show it (`EditMenu` in
/// ios/Runner/IntegrationBridge.swift). Where it can't, [fallback] (the
/// Flutter-drawn toolbar) is shown instead, and from then on.
class NativeEditMenu extends StatefulWidget {
  final TextSelectionToolbarAnchors anchors;
  final List<NativeMenuItem> items;

  /// The menu was closed by iOS (a tap elsewhere), not by a button.
  final VoidCallback onHide;

  final WidgetBuilder fallback;

  const NativeEditMenu({super.key, required this.anchors, required this.items, required this.onHide, required this.fallback});

  /// Whether to try it here: iOS 16 or later (which is when Flutter says the
  /// system menu can show), and it hasn't failed before.
  static bool available(BuildContext context) =>
      !kIsWeb &&
      !_failed &&
      defaultTargetPlatform == TargetPlatform.iOS &&
      (MediaQuery.maybeSupportsShowingSystemContextMenu(context) ?? false);

  /// Forgets that it failed, for tests.
  @visibleForTesting
  static void debugReset() => _failed = false;

  static const _channel = MethodChannel('amud/edit_menu');
  static bool _failed = false;
  static bool _listening = false;
  static _NativeEditMenuState? _shown;
  static int _lastId = 0;

  /// The buttons of the last menu shown, by its id: a press can come after
  /// iOS has said the menu closed, and this widget is gone.
  static ({int id, List<NativeMenuItem> items})? _last;

  /// Shows Look Up for [text] (the dictionary), pointing at [rect].
  static Future<void> lookUp(String text, Rect rect) => _channel.invokeMethod('lookUp', {'text': text, 'rect': _rect(rect)});

  /// Shows the share sheet for [text], pointing at [rect] (iPad).
  static Future<void> share(String text, Rect rect) => _channel.invokeMethod('share', {'text': text, 'rect': _rect(rect)});

  /// The rect the menu points at: the selection, from the top of its first
  /// line to the bottom of its last.
  static Rect targetRect(TextSelectionToolbarAnchors a) {
    final bottom = a.secondaryAnchor ?? a.primaryAnchor;
    return Rect.fromLTRB(a.primaryAnchor.dx - 1, a.primaryAnchor.dy, a.primaryAnchor.dx + 1, bottom.dy < a.primaryAnchor.dy ? a.primaryAnchor.dy : bottom.dy);
  }

  static Map<String, double> _rect(Rect r) => {'x': r.left, 'y': r.top, 'width': r.width, 'height': r.height};

  static void _listen() {
    if (_listening) return;
    _listening = true;
    _channel.setMethodCallHandler((call) async {
      final args = (call.arguments as Map?)?.cast<String, Object?>() ?? const {};
      switch (call.method) {
        case 'pressed':
          final last = _last;
          final i = args['item'] as int?;
          if (last == null || last.id != args['id'] || i == null || i < 0 || i >= last.items.length) return;
          _last = null;
          last.items[i].onPressed();
        case 'hidden':
          final s = _shown;
          if (s != null && s._id == args['id']) s.widget.onHide();
      }
    });
  }

  @override
  State<NativeEditMenu> createState() => _NativeEditMenuState();
}

class _NativeEditMenuState extends State<NativeEditMenu> {
  int _id = 0;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _show();
  }

  @override
  void didUpdateWidget(NativeEditMenu old) {
    super.didUpdateWidget(old);
    if (_failed) return;
    final moved = NativeEditMenu.targetRect(old.anchors) != NativeEditMenu.targetRect(widget.anchors);
    final relabeled = !listEquals([for (final i in old.items) i.title], [for (final i in widget.items) i.title]);
    if (moved || relabeled) _show();
  }

  Future<void> _show() async {
    NativeEditMenu._listen();
    NativeEditMenu._shown = this;
    final id = _id = ++NativeEditMenu._lastId;
    NativeEditMenu._last = (id: id, items: widget.items);
    bool shown;
    try {
      shown = await NativeEditMenu._channel.invokeMethod<bool>('show', {
            'id': id,
            'rect': NativeEditMenu._rect(NativeEditMenu.targetRect(widget.anchors)),
            'items': [for (final i in widget.items) i.title],
          }) ??
          false;
    } catch (_) {
      shown = false;
    }
    if (!shown && mounted && id == _id) {
      NativeEditMenu._failed = true;
      setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    if (NativeEditMenu._shown == this) {
      NativeEditMenu._shown = null;
      if (!_failed) NativeEditMenu._channel.invokeMethod('hide', {'id': _id}).catchError((_) {});
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _failed ? widget.fallback(context) : const SizedBox.shrink();
}
