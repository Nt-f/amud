import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

/// A sheet from the bottom that moves as UIKit's do (iOS 26): it comes up on
/// a spring, follows a finger put down anywhere on it, and is flicked away.
/// A list in it scrolls first; from its top, the same pull takes the sheet.
class GlassSheetRoute<T> extends PopupRoute<T> {
  final WidgetBuilder builder;
  final CapturedThemes themes;

  /// How much of the screen it may take.
  final double maxHeight;
  GlassSheetRoute({required this.builder, required this.themes, required this.barrierLabel, this.maxHeight = 0.92});

  @override
  final String barrierLabel;

  @override
  bool get barrierDismissible => true;

  @override
  Color get barrierColor => const Color(0x59000000);

  @override
  Curve get barrierCurve => Curves.linear;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 400);

  static final _spring = SpringDescription.withDampingRatio(mass: 1, stiffness: 520);

  /// Sheet heights a second, upward: a flick carries on into the spring.
  double _velocity = 0;

  @override
  Simulation createSimulation({required bool forward}) => _springTo(forward ? 1 : 0);

  Simulation _springTo(double end) {
    final v = _velocity;
    _velocity = 0;
    return SpringSimulation(_spring, controller!.value, end, v, snapToEnd: true);
  }

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) =>
      themes.wrap(_Sheet(route: this, maxHeight: maxHeight, child: Builder(builder: builder)));

  bool _held = false;

  /// The finger moves the sheet [dy] down. Answers what's left of a push
  /// upward once the sheet is all the way up.
  double _move(double dy, double height) {
    if (!isActive || height <= 0) return 0;
    _held = true;
    final to = controller!.value - dy / height;
    controller!.value = to.clamp(0.001, 1);
    return to > 1 ? (1 - to) * height : 0;
  }

  bool get _down => _held && controller!.value < 1;

  /// The finger lets go, at [velocity] down the screen.
  void _release(double velocity, double height) {
    if (!_held) return;
    _held = false;
    if (!isActive || height <= 0) return;
    // A flick down, or let go more than a third of the way down.
    final gone = velocity > 600 || (velocity > -100 && controller!.value < 0.67);
    _velocity = -velocity / height;
    if (gone && isCurrent && popDisposition != RoutePopDisposition.doNotPop) {
      navigator!.pop();
    } else {
      controller!.animateWith(_springTo(1));
    }
  }
}

class _Sheet extends StatefulWidget {
  final GlassSheetRoute<dynamic> route;
  final double maxHeight;
  final Widget child;
  const _Sheet({required this.route, required this.maxHeight, required this.child});

  @override
  State<_Sheet> createState() => _SheetState();
}

class _SheetState extends State<_Sheet> {
  final _key = GlobalKey();
  late final _physics = _SheetPhysics(this);

  double get _height => (_key.currentContext?.findRenderObject() as RenderBox?)?.size.height ?? 0;
  bool get down => widget.route._down;
  bool get held => widget.route._held;
  double move(double dy) => widget.route._move(dy, _height);
  void release(double velocity) => widget.route._release(velocity, _height);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l = MaterialLocalizations.of(context);
    final scrolling = ScrollConfiguration.of(context);
    return SafeArea(
      bottom: false,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: AnimatedBuilder(
          animation: widget.route.animation!,
          builder: (context, child) => FractionalTranslation(translation: Offset(0, 1 - widget.route.animation!.value), child: child),
          child: ConstrainedBox(
            key: _key,
            constraints: BoxConstraints(maxWidth: 640, maxHeight: MediaQuery.sizeOf(context).height * widget.maxHeight),
            child: Semantics(
              scopesRoute: true,
              namesRoute: true,
              label: l.dialogLabel,
              explicitChildNodes: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onVerticalDragUpdate: (d) => move(d.primaryDelta!),
                onVerticalDragEnd: (d) => release(d.primaryVelocity ?? 0),
                onVerticalDragCancel: () => release(0),
                child: Padding(
                  // Off the screen's edges, as a partial sheet sits on iOS 26.
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                  child: Material(
                    // Solid: a blur this size, made again on each frame of
                    // the way up, is what made sheets stutter.
                    color: scheme.brightness == Brightness.dark ? scheme.surfaceContainerHigh : scheme.surface,
                    clipBehavior: Clip.antiAlias,
                    shape: const RoundedSuperellipseBorder(borderRadius: BorderRadius.all(Radius.circular(34))),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Semantics(
                        label: l.modalBarrierDismissLabel,
                        button: true,
                        onTap: () => Navigator.maybePop(context),
                        child: Padding(
                          padding: const EdgeInsets.only(top: 6, bottom: 12),
                          child: SizedBox(
                            width: 36,
                            height: 5,
                            child: DecoratedBox(decoration: ShapeDecoration(shape: const StadiumBorder(), color: scheme.onSurface.withValues(alpha: 0.28))),
                          ),
                        ),
                      ),
                      Flexible(
                        child: NotificationListener<ScrollEndNotification>(
                          // A scroll view with an ending of its own (a wheel).
                          onNotification: (_) {
                            if (held) release(0);
                            return false;
                          },
                          child: ScrollConfiguration(
                            behavior: scrolling.copyWith(physics: _physics.applyTo(scrolling.getScrollPhysics(context))),
                            child: RepaintBoundary(child: widget.child),
                          ),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Scrolling inside a sheet: at the top, pulling down moves the sheet.
class _SheetPhysics extends ScrollPhysics {
  final _SheetState sheet;
  const _SheetPhysics(this.sheet, {super.parent});

  @override
  _SheetPhysics applyTo(ScrollPhysics? ancestor) => _SheetPhysics(sheet, parent: buildParent(ancestor));

  bool _mine(ScrollMetrics p) => p.axisDirection == AxisDirection.down;

  // Also a list short enough not to scroll.
  @override
  bool shouldAcceptUserOffset(ScrollMetrics position) => _mine(position) || super.shouldAcceptUserOffset(position);

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) {
    if (_mine(position) && (sheet.down || (offset > 0 && position.pixels <= position.minScrollExtent))) {
      final left = sheet.move(offset);
      return left == 0 ? 0 : super.applyPhysicsToUserOffset(position, left);
    }
    return super.applyPhysicsToUserOffset(position, offset);
  }

  @override
  Simulation? createBallisticSimulation(ScrollMetrics position, double velocity) {
    if (_mine(position) && sheet.held) {
      final down = sheet.down;
      sheet.release(-velocity);
      if (down) return null;
    }
    return super.createBallisticSimulation(position, velocity);
  }
}
