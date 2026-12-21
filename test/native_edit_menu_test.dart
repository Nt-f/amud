import 'package:amud/core/native_edit_menu.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _channel = MethodChannel('amud/edit_menu');

/// iOS's edit menu, with the Runner's side of the channel answering [shows].
Future<List<MethodCall>> _pump(WidgetTester t, {required List<NativeMenuItem> items, VoidCallback? onHide, bool shows = true}) async {
  final calls = <MethodCall>[];
  t.binding.defaultBinaryMessenger.setMockMethodCallHandler(_channel, (call) async {
    calls.add(call);
    return call.method == 'show' ? shows : null;
  });
  addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(_channel, null));
  debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
  await t.pumpWidget(MaterialApp(
    home: MediaQuery(
      data: const MediaQueryData(supportsShowingSystemContextMenu: true),
      child: Builder(
        builder: (context) {
          expect(NativeEditMenu.available(context), isTrue);
          return NativeEditMenu(
            anchors: const TextSelectionToolbarAnchors(primaryAnchor: Offset(100, 200), secondaryAnchor: Offset(100, 240)),
            items: items,
            onHide: onHide ?? () {},
            fallback: (_) => const Text('flutter toolbar'),
          );
        },
      ),
    ),
  ));
  await t.pump();
  return calls;
}

Future<void> _fromIos(WidgetTester t, String method, Map<String, Object?> args) =>
    t.binding.defaultBinaryMessenger.handlePlatformMessage(_channel.name, _channel.codec.encodeMethodCall(MethodCall(method, args)), (_) {});

void main() {
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    NativeEditMenu.debugReset();
  });

  testWidgets("shows iOS's menu at the selection, and a press runs its button", (t) async {
    final pressed = <String>[];
    final calls = await _pump(t, items: [
      (title: 'Copy', onPressed: () => pressed.add('copy')),
      (title: 'Report', onPressed: () => pressed.add('report')),
    ]);
    final show = calls.singleWhere((c) => c.method == 'show');
    final args = (show.arguments as Map).cast<String, Object?>();
    expect(args['items'], ['Copy', 'Report']);
    expect(args['rect'], {'x': 99.0, 'y': 200.0, 'width': 2.0, 'height': 40.0});
    expect(find.text('flutter toolbar'), findsNothing);
    await _fromIos(t, 'pressed', {'id': args['id'], 'item': 1});
    expect(pressed, ['report']);
    // A press for an older menu does nothing.
    await _fromIos(t, 'pressed', {'id': (args['id'] as int) - 1, 'item': 0});
    expect(pressed, ['report']);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('closed by iOS: tells the selection; closed by Flutter: hides it', (t) async {
    var hidden = 0;
    final calls = await _pump(t, items: [(title: 'Copy', onPressed: () {})], onHide: () => hidden++);
    final id = ((calls.single.arguments as Map)['id']) as int;
    await _fromIos(t, 'hidden', {'id': id - 1});
    expect(hidden, 0);
    await _fromIos(t, 'hidden', {'id': id});
    expect(hidden, 1);
    await t.pumpWidget(const SizedBox());
    expect(calls.last.method, 'hide');
    expect((calls.last.arguments as Map)['id'], id);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('a press that comes after iOS said the menu closed still runs', (t) async {
    var pressed = 0;
    late List<MethodCall> calls;
    calls = await _pump(t, items: [(title: 'Report', onPressed: () => pressed++)]);
    final id = ((calls.single.arguments as Map)['id']) as int;
    await _fromIos(t, 'hidden', {'id': id});
    // The selection hid its menu: the widget is gone.
    await t.pumpWidget(const SizedBox());
    await _fromIos(t, 'pressed', {'id': id, 'item': 0});
    expect(pressed, 1);
    // Once only.
    await _fromIos(t, 'pressed', {'id': id, 'item': 0});
    expect(pressed, 1);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets("where the Runner can't show it, Flutter's toolbar instead", (t) async {
    await _pump(t, items: [(title: 'Copy', onPressed: () {})], shows: false);
    await t.pump();
    expect(find.text('flutter toolbar'), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });
}
