import 'dart:io';

import 'package:amud/core/l10n.dart';
import 'package:amud/core/review_prompt.dart';
import 'package:amud/core/settings.dart';
import 'package:amud/core/storage.dart';
import 'package:amud/features/integrations/prayer_links.dart';
import 'package:amud/features/integrations/store_scenes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final day0 = DateTime(2026, 11, 1, 20);

  group('review prompt', () {
    test('asks only after three finishes and a week of use', () {
      expect(shouldAskForReview(ReviewPromptState(firstUse: day0, finishes: 2), day0.add(const Duration(days: 30))), isFalse);
      expect(shouldAskForReview(ReviewPromptState(firstUse: day0, finishes: 3), day0.add(const Duration(days: 6))), isFalse);
      expect(shouldAskForReview(ReviewPromptState(firstUse: day0, finishes: 3), day0.add(const Duration(days: 7))), isTrue);
    });

    test('waits four months after asking', () {
      final asked = day0.add(const Duration(days: 10));
      final s = ReviewPromptState(firstUse: day0, finishes: 9, lastAsked: asked);
      expect(shouldAskForReview(s, asked.add(const Duration(days: 119))), isFalse);
      expect(shouldAskForReview(s, asked.add(const Duration(days: 120))), isTrue);
    });

    test('counts finishes in storage and keeps the first day', () async {
      final dir = await Directory.systemTemp.createTemp('review');
      addTearDown(() => dir.delete(recursive: true));
      final storage = await Storage.openAt(dir.path, name: 'review');
      noteFirstUse(storage, now: day0);
      noteFirstUse(storage, now: day0.add(const Duration(days: 5)));
      countFinish(storage, day0.add(const Duration(days: 1)));
      final s = countFinish(storage, day0.add(const Duration(days: 2)));
      expect(s.finishes, 2);
      expect(s.firstUse, day0);
      expect(ReviewPromptState.fromJson(s.toJson())!.finishes, 2);
    });
  });

  group('screen on top', () {
    // A reader in a tab's own navigator, inside the root one, like the
    // Torah tab under go_router's StatefulShellRoute.
    Future<BuildContext> reader(WidgetTester t, {bool tabShowing = true}) async {
      late BuildContext inner;
      await t.pumpWidget(MaterialApp(
        home: TickerMode(
          enabled: tabShowing,
          child: Navigator(
            onGenerateRoute: (_) => MaterialPageRoute(builder: (c) {
              inner = c;
              return const Text('reader');
            }),
          ),
        ),
      ));
      return inner;
    }

    testWidgets('a reader with nothing over it', (t) async {
      expect(screenOnTop(await reader(t)), isTrue);
    });

    testWidgets('not under a dialog on the root navigator', (t) async {
      final c = await reader(t);
      showDialog<void>(context: c, builder: (_) => const AlertDialog(title: Text('Sefer Tehillim completed!')));
      await t.pumpAndSettle();
      expect(screenOnTop(c), isFalse);
    });

    testWidgets('not under a page pushed on the root navigator', (t) async {
      final c = await reader(t);
      Navigator.of(c, rootNavigator: true).push(MaterialPageRoute<void>(builder: (_) => const Text('siddur')));
      await t.pumpAndSettle();
      expect(screenOnTop(c), isFalse);
    });

    testWidgets('not in a tab that is hidden', (t) async {
      expect(screenOnTop(await reader(t, tabShowing: false)), isFalse);
    });
  });

  group('store scenes', () {
    test('are off in every build made without the define', () {
      expect(storeScenesEnabled, isFalse);
      // The capture link stays an ordinary link: its scene changes nothing.
      expect(
        routeFromLink(Uri.parse('amud://pray/maariv?scene=book:chabad;lang:he')),
        isNot(contains('/setup')),
      );
    });

    test('read every key, and fall back to defaults', () {
      final s = StoreScene.parse('book:chabad;lang:he;opinion:baalHatanya;spelling:israeli;at:2027-05-06T20:40')!;
      expect(s.book, 'Weekday Siddur Chabad');
      expect(s.language, UiLanguage.he);
      expect(s.opinion, ZmanimOpinion.baalHatanya);
      expect(s.ashkenaziSpelling, isFalse);
      expect(s.at, DateTime(2027, 5, 6, 20, 40));
      expect(s.layout, TextLayout.interleaved);
      expect(StoreScene.parse('layout:hebrewOnly')!.layout, TextLayout.hebrewOnly);
      final plain = StoreScene.parse('')!;
      expect(plain.book, 'Siddur Ashkenaz');
      expect(plain.language, UiLanguage.en);
      expect(plain.at, isNull);
      expect(StoreScene.parse('book:sefard')!.book, 'Siddur Sefard');
      expect(StoreScene.parse('book:koren'), isNull, reason: 'Koren was removed');
      expect(StoreScene.parse('book:Siddur Ashkenaz'), isNull);
      expect(StoreScene.parse('lang:fr'), isNull);
      expect(StoreScene.parse('color:blue'), isNull);
    });
  });
}
