import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'analytics.dart';
import 'glass.dart';
import 'providers.dart';

/// For reading screens with focus mode ([focusModeProvider]): it lasts
/// while readers are open, so it survives moving to the next section
/// (which swaps one reader for another), and ends when the last one closes.
mixin FocusModeReader<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  static int _open = 0;
  late final StateController<bool> focusMode;
  final _opened = Stopwatch()..start();
  Map<String, Object?>? _text;
  String? _textKey;

  /// What's being read, once it's known: logged as `text_open` now, and as
  /// `text_read` with the time spent when the reader closes.
  void readingText(Map<String, Object?> info) {
    final key = info.toString();
    if (key == _textKey) return;
    _textKey = key;
    _text = {'reader': T.toString(), ...info};
    analytics.event('text_open', _text!);
  }

  @override
  void initState() {
    super.initState();
    _open++;
    focusMode = ref.read(focusModeProvider.notifier);
  }

  @override
  void dispose() {
    _open--;
    // How long each text stays open (a few seconds is a look, not a read).
    analytics.event('text_read', {...(_text ?? {'reader': T.toString()}), 'seconds': _opened.elapsed.inSeconds});
    // Providers can't change while the tree is being torn down.
    scheduleMicrotask(() {
      if (_open == 0 && focusMode.mounted) focusMode.state = false;
    });
    super.dispose();
  }

  void toggleFocusMode() {
    focusMode.state = !focusMode.state;
    analytics.event('focus_mode', {'on': focusMode.state, 'reader': T.toString()});
  }
}

/// Calls [onDoubleTap] on a double tap anywhere in [child], found from raw
/// pointer events so single taps on rows aren't delayed and scrolling isn't
/// disturbed.
class DoubleTapListener extends StatefulWidget {
  final VoidCallback onDoubleTap;
  final Widget child;
  const DoubleTapListener({super.key, required this.onDoubleTap, required this.child});

  @override
  State<DoubleTapListener> createState() => _DoubleTapListenerState();
}

class _DoubleTapListenerState extends State<DoubleTapListener> {
  Offset? _downAt;
  Duration? _downTime;
  (Offset, Duration)? _lastTap;

  void _up(PointerUpEvent e) {
    final down = _downAt, downTime = _downTime;
    _downAt = null;
    if (down == null || downTime == null) return;
    final isTap = (e.position - down).distance < kTouchSlop && e.timeStamp - downTime < kLongPressTimeout;
    if (!isTap) {
      _lastTap = null;
      return;
    }
    final last = _lastTap;
    if (last != null && e.timeStamp - last.$2 < kDoubleTapTimeout && (e.position - last.$1).distance < kDoubleTapSlop) {
      _lastTap = null;
      widget.onDoubleTap();
    } else {
      _lastTap = (e.position, e.timeStamp);
    }
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (e) {
          _downAt = e.position;
          _downTime = e.timeStamp;
        },
        onPointerUp: _up,
        onPointerCancel: (_) => _downAt = null,
        child: widget.child,
      );
}

/// A reader's top bars, which slide up out of view in focus mode.
class FocusModeBars extends ConsumerWidget {
  final Widget child;
  const FocusModeBars({super.key, required this.child});

  static const slide = Duration(milliseconds: 250);

  @override
  Widget build(BuildContext context, WidgetRef ref) => ClipRect(
        child: AnimatedAlign(
          duration: slide,
          curve: Curves.easeInOutCubic,
          alignment: Alignment.bottomCenter,
          heightFactor: ref.watch(focusModeProvider) ? 0 : 1,
          child: child,
        ),
      );
}

/// The text below [FocusModeBars], kept clear of the status bar once the
/// bars are gone.
class FocusModeBody extends ConsumerWidget {
  final Widget child;
  const FocusModeBody({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) => AnimatedPadding(
        duration: FocusModeBars.slide,
        curve: Curves.easeInOutCubic,
        padding: EdgeInsets.only(top: ref.watch(focusModeProvider) ? MediaQuery.paddingOf(context).top : 0),
        child: child,
      );
}

/// A reader's page: [bars] (its app bar and the strips under it) over
/// [body], the text, the bars sliding away in focus mode. On iOS 26 the
/// bars float over the text on one sheet of Liquid Glass and the text
/// scrolls under them, as Apple's guidelines put the navigation layer: the
/// text's scroll view starts below them by [pagePadding], which reads
/// [ReaderInset]. Elsewhere the bars sit above the text, as they always
/// have ([FocusModeBars] over [FocusModeBody]).
class ReaderFrame extends ConsumerStatefulWidget {
  final Widget bars;
  final Widget body;

  /// The bars' height, as it changes: a reader that scrolls to a place
  /// keeps that place below them.
  final ValueChanged<double>? onBarsHeight;
  const ReaderFrame({super.key, required this.bars, required this.body, this.onBarsHeight});

  @override
  ConsumerState<ReaderFrame> createState() => _ReaderFrameState();
}

class _ReaderFrameState extends ConsumerState<ReaderFrame> {
  double _height = 0;

  void _measured(double h) {
    if (h == _height || !mounted) return;
    setState(() => _height = h);
    widget.onBarsHeight?.call(h);
  }

  @override
  Widget build(BuildContext context) {
    if (!isLiquidGlass) {
      return Column(children: [
        FocusModeBars(child: widget.bars),
        Expanded(child: FocusModeBody(child: widget.body)),
      ]);
    }
    final focus = ref.watch(focusModeProvider);
    final status = MediaQuery.paddingOf(context).top;
    final theme = Theme.of(context);
    return Stack(children: [
      // The text keeps its place as the bars come and go: room for them
      // stays at its start, and the rest scrolls under where they were.
      Positioned.fill(child: ReaderInset(top: _height, child: widget.body)),
      Positioned(
        top: 0,
        left: 0,
        right: 0,
        child: FocusModeBars(
          child: MeasureHeight(
            onHeight: _measured,
            child: Stack(children: [
              // One sheet of glass behind the bar and its strips; it keeps
              // more colour at its lower edge, where the strips' text is.
              const Positioned.fill(child: GlassBackdrop(fadeTo: 0.6)),
              Theme(
                data: theme.copyWith(
                  appBarTheme: theme.appBarTheme.copyWith(
                      backgroundColor: Colors.transparent,
                      surfaceTintColor: Colors.transparent,
                      elevation: 0,
                      scrolledUnderElevation: 0),
                ),
                child: GlassBars(child: widget.bars),
              ),
            ]),
          ),
        ),
      ),
      // A short fade under the glass, so the text goes under it softly
      // rather than at a line, as Apple's scroll edge effect does.
      Positioned(
        top: _height,
        left: 0,
        right: 0,
        height: 14,
        child: IgnorePointer(
          child: AnimatedOpacity(
            opacity: focus ? 0 : 1,
            duration: FocusModeBars.slide,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [theme.colorScheme.surface.withValues(alpha: 0.5), theme.colorScheme.surface.withValues(alpha: 0)],
                ),
              ),
            ),
          ),
        ),
      ),
      // In focus mode, glass behind the status bar alone.
      Positioned(
        top: 0,
        left: 0,
        right: 0,
        height: status,
        child: IgnorePointer(
          child: AnimatedOpacity(
            opacity: focus ? 1 : 0,
            duration: FocusModeBars.slide,
            child: const GlassBackdrop(fadeTo: 0.6),
          ),
        ),
      ),
    ]);
  }
}

/// How much of the top of a [ReaderFrame]'s text its floating bars cover
/// (iOS 26): [pagePadding] starts the text's scroll view below them.
class ReaderInset extends InheritedWidget {
  final double top;
  const ReaderInset({super.key, required this.top, required super.child});

  static double? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ReaderInset>()?.top;

  @override
  bool updateShouldNotify(ReaderInset old) => old.top != top;
}

/// Reports its child's height after layout, when it changes.
class MeasureHeight extends SingleChildRenderObjectWidget {
  final ValueChanged<double> onHeight;
  const MeasureHeight({super.key, required this.onHeight, required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderMeasureHeight(onHeight);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) => (renderObject as _RenderMeasureHeight).onHeight = onHeight;
}

class _RenderMeasureHeight extends RenderProxyBox {
  ValueChanged<double> onHeight;
  double? _last;
  _RenderMeasureHeight(this.onHeight);

  @override
  void performLayout() {
    super.performLayout();
    final h = size.height;
    if (h == _last) return;
    _last = h;
    WidgetsBinding.instance.addPostFrameCallback((_) => onHeight(h));
  }
}
