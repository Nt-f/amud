import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:amud/core/providers.dart';
import 'package:amud/core/storage.dart';
import 'package:amud/features/home/card_registry.dart';
import 'package:amud/features/learning/openscroll.dart';
import 'package:amud/core/content.dart';
import 'package:amud/features/torah/learning_segments.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebcal/hebcal.dart';

void main() {
  test('saved dashboards get the calendar card under Shabbat & next zman', () async {
    final dir = await Directory.systemTemp.createTemp('dash');
    addTearDown(() => dir.delete(recursive: true));
    final storage = await Storage.openAt(dir.path);
    await storage.writeJson('dashboardVersion', 2);
    await storage.writeJson('dashboard', [
      for (final t in ['hebrewDate', 'learning', 'minyan', 'candles', 'nextZman', 'zmanimList', 'upcoming'])
        CardConfig(id: t, type: t).toJson(),
    ]);
    final c = ProviderContainer(overrides: [storageProvider.overrideWithValue(storage)]);
    addTearDown(c.dispose);
    final types = [for (final x in c.read(dashboardProvider)) x.type];
    expect(types,
        ['hebrewDate', 'nextUp', 'levanaWindow', 'learning', 'minyan', 'candles', 'nextZman', 'calendar', 'zmanimList', 'upcoming']);
    expect(c.read(dashboardProvider).firstWhere((x) => x.type == 'calendar').span, 2);
  });

  test('saved dashboards get Kiddush Levana under the Omer, shown only while open', () async {
    final dir = await Directory.systemTemp.createTemp('dash');
    addTearDown(() => dir.delete(recursive: true));
    final storage = await Storage.openAt(dir.path);
    await storage.writeJson('dashboardVersion', 3);
    await storage.writeJson('dashboard', [
      for (final t in ['hebrewDate', 'omer', 'todayInSiddur', 'upcoming', 'levanaWindow'])
        CardConfig(id: t, type: t, settings: t == 'levanaWindow' ? const {'onlyWhenOpen': false} : const {}).toJson(),
    ]);
    final c = ProviderContainer(overrides: [storageProvider.overrideWithValue(storage)]);
    addTearDown(c.dispose);
    final cards = c.read(dashboardProvider);
    expect([for (final x in cards) x.type], ['hebrewDate', 'nextUp', 'omer', 'levanaWindow', 'todayInSiddur', 'upcoming']);
    // A card the user already had keeps its own setting.
    expect(cards.firstWhere((x) => x.type == 'levanaWindow').setting<bool>('onlyWhenOpen', true), isFalse);
  });

  test('saved dashboards get Next up under the date, once', () async {
    final dir = await Directory.systemTemp.createTemp('dash');
    addTearDown(() => dir.delete(recursive: true));
    final storage = await Storage.openAt(dir.path);
    await storage.writeJson('dashboardVersion', 4);
    await storage.writeJson('dashboard', [
      for (final t in ['omer', 'hebrewDate', 'nextZman']) CardConfig(id: 'd13', type: t).toJson(),
    ]);
    final c = ProviderContainer(overrides: [storageProvider.overrideWithValue(storage)]);
    addTearDown(c.dispose);
    final cards = c.read(dashboardProvider);
    expect([for (final x in cards) x.type], ['omer', 'hebrewDate', 'nextUp', 'nextZman']);
    expect(cards[2].span, 2);
    expect(cards[2].id, isNot('d13'));
  });

  test('dashboard v6: the old default takes the new arrangement with its settings; an arranged one stays', () async {
    const v5 = [
      ('hebrewDate', 2), ('nextUp', 2), ('omer', 2), ('levanaWindow', 2), ('todayInSiddur', 2), ('quickPrayers', 2), ('learning', 1),
      ('minyan', 1), ('candles', 1), ('nextZman', 1), ('calendar', 2), ('zmanimList', 2), ('upcoming', 2), //
    ];
    Future<List<CardConfig>> open(String name, List<(String, int)> cards) async {
      final dir = await Directory.systemTemp.createTemp(name);
      addTearDown(() => dir.delete(recursive: true));
      final storage = await Storage.openAt(dir.path, name: name);
      await storage.writeJson('dashboardVersion', 5);
      await storage.writeJson('dashboard', [
        for (final (i, (type, span)) in cards.indexed)
          CardConfig(id: 'x$i', type: type, span: span, settings: type == 'zmanimList' ? const {'keys': ['sunset']} : const {}).toJson(),
      ]);
      final c = ProviderContainer(overrides: [storageProvider.overrideWithValue(storage)]);
      addTearDown(c.dispose);
      return c.read(dashboardProvider);
    }

    final fresh = await open('v6default', v5);
    expect([for (final x in fresh) (x.type, x.span)], [for (final x in defaultDashboard) (x.type, x.span)]);
    expect(fresh.firstWhere((x) => x.type == 'zmanimList').settings['keys'], ['sunset']);
    final arranged = [v5[1], v5[0], ...v5.skip(2)];
    expect([for (final x in await open('v6arranged', arranged)) (x.type, x.span)], arranged);
  });

  test('texts saved for the retired readers go; notes, fonts and the Chumash stay', () async {
    final dir = await Directory.systemTemp.createTemp('retired');
    addTearDown(() => dir.delete(recursive: true));
    final s = await Storage.openAt(dir.path, name: 'retired');
    for (final k in ['gemara3:Berakhot:2a', 'study2:Mishnah Peah:1', 'interlinear:Berakhot:2a', 'dafPrint2:Berakhot:2a', 'torah:kitzur']) {
      await s.writeBlob(k, [1]);
    }
    const kept = ['font:gf_Rubik', 'shnayim-mikra:1', 'shnayim-mikra-rashi:1'];
    for (final k in kept) {
      await s.writeBlob(k, [1]);
    }
    await s.writeJson('interlinearSha:bavli/Berakhot', 'x');
    await s.writeJson('dafPrint2Sha:Berakhot', 'x');
    await s.writeJson('gemaraMarks', {'notes': {'Berakhot:2a:1': 'mine'}});
    await dropRetiredTexts(s);
    expect(s.blobKeys, unorderedEquals(kept));
    expect(s.jsonKeys, ['gemaraMarks']);
  });

  test('learning opens in OpenScroll, on the day', () {
    final day = PlainDate(2027, 1, 5);
    expect('${openScrollLink(learningPage('dafYomi', day)!)}', 'https://openscroll.ink/app/#/learn?cal=dafyomi&day=2027-01-05');
    expect(learningPage('kitzurShulchanAruch', day), 'learn?cal=kitzurshulchanaruch&day=2027-01-05');
    expect(learningPage('nachYomi', day), isNull);
    for (final g in learningSegments) {
      expect(learningPage(g.schedule!, day), isNotNull, reason: g.id);
    }
    // What its links take: a tractate's name, a shelf's or a book's.
    for (final b in learningBooks) {
      expect(b.page, matches(RegExp(r'^library/[a-z-]+/[a-z-]+$')));
      if (b.gemara) expect(b.daf('2a'), matches(RegExp(r'^daf/[a-z_]+/2a$')));
    }
  });
}
