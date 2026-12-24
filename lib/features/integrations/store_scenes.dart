import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n.dart';
import '../../core/providers.dart';
import '../../core/settings.dart';
import '../setup/whats_new.dart';

/// App Store screenshots (tool/store/capture_screens.sh) need the app in a
/// given siddur, language, zmanim opinion and moment: the Chabad page in
/// Nusach Ari, the Omer page on a night of the Omer. Settings live in Hive,
/// out of the simulator's reach, so a capture link carries them:
///
///     amud://pray/maariv?scene=book:chabad;lang:he;at:2027-05-11T21:15
///
/// Only a build made with `--dart-define=AMUD_STORE_SCENES=true` reads it.
/// Every other build, the shipped ones included, has none of this.
const storeScenesEnabled = bool.fromEnvironment('AMUD_STORE_SCENES');

class StoreScene {
  final String book;
  final UiLanguage language;
  final ZmanimOpinion opinion;
  final bool ashkenaziSpelling;
  final TextLayout layout;
  final DateTime? at;

  /// The reader goes into focus mode a little after it opens.
  final bool focus;
  const StoreScene({
    this.book = 'Siddur Ashkenaz',
    this.language = UiLanguage.en,
    this.opinion = ZmanimOpinion.gra,
    this.ashkenaziSpelling = true,
    this.layout = TextLayout.interleaved,
    this.at,
    this.focus = false,
  });

  /// `key:value;key:value` with keys book (a corpus file's name: ashkenaz,
  /// sefard, edot_hamizrach, chabad), lang (en, he, yi), opinion (gra,
  /// mga, baalHatanya), spelling (ashkenazi, israeli), layout (a TextLayout;
  /// interleaved unless given, since most captions promise the English),
  /// at (local time) and focus (on, off).
  /// What's left out takes the default, so one scene never leaks into the
  /// next. Null if anything can't be read.
  static StoreScene? parse(String s) {
    var scene = const StoreScene();
    for (final part in s.split(';').where((p) => p.trim().isNotEmpty)) {
      final i = part.indexOf(':');
      if (i < 0) return null;
      final key = part.substring(0, i).trim(), value = part.substring(i + 1).trim();
      switch (key) {
        case 'book':
          final title = corpusFiles.entries.where((e) => e.value.endsWith('/$value.json.gz')).firstOrNull?.key;
          if (title == null) return null;
          scene = scene._with(book: title);
        case 'lang':
          final l = UiLanguage.values.where((l) => l.name == value).firstOrNull;
          if (l == null) return null;
          scene = scene._with(language: l);
        case 'opinion':
          final o = ZmanimOpinion.values.where((o) => o.name == value).firstOrNull;
          if (o == null) return null;
          scene = scene._with(opinion: o);
        case 'spelling':
          if (value != 'ashkenazi' && value != 'israeli') return null;
          scene = scene._with(ashkenaziSpelling: value == 'ashkenazi');
        case 'layout':
          final l = TextLayout.values.where((l) => l.name == value).firstOrNull;
          if (l == null) return null;
          scene = scene._with(layout: l);
        case 'at':
          final t = DateTime.tryParse(value);
          if (t == null) return null;
          scene = scene._with(at: t);
        case 'focus':
          if (value != 'on' && value != 'off') return null;
          scene = scene._with(focus: value == 'on');
        default:
          return null;
      }
    }
    return scene;
  }

  StoreScene _with({String? book, UiLanguage? language, ZmanimOpinion? opinion, bool? ashkenaziSpelling, TextLayout? layout, DateTime? at, bool? focus}) =>
      StoreScene(
        book: book ?? this.book,
        language: language ?? this.language,
        opinion: opinion ?? this.opinion,
        ashkenaziSpelling: ashkenaziSpelling ?? this.ashkenaziSpelling,
        layout: layout ?? this.layout,
        at: at ?? this.at,
        focus: focus ?? this.focus,
      );
}

/// If [uri] is a capture link and this build reads them, sets the scene
/// up and returns where to go (the link without `scene`); otherwise null.
String? takeStoreScene(Ref ref, Uri uri) {
  if (!storeScenesEnabled) return null;
  final raw = uri.queryParameters['scene'];
  if (raw == null) return null;
  final scene = StoreScene.parse(raw);
  if (scene == null) return null;
  // Not while the router is building.
  scheduleMicrotask(() {
    storeClockOffset = scene.at == null ? Duration.zero : scene.at!.difference(DateTime.now());
    ref.invalidate(nowProvider);
    ref.read(settingsProvider.notifier).update((s) => s.copyWith(
          defaultBook: () => scene.book,
          uiLanguage: scene.language,
          opinion: scene.opinion,
          ashkenaziSpelling: scene.ashkenaziSpelling,
          layout: scene.layout,
          setupDone: true,
          seenFeatures: latestFeature,
        ));
  });
  // Long enough to see the bars go: Maestro's double tap is too slow for one.
  if (scene.focus) Timer(const Duration(seconds: 6), () => ref.read(focusModeProvider.notifier).state = true);
  final rest = {...uri.queryParameters}..remove('scene');
  return Uri(path: uri.path.isEmpty ? '/' : uri.path, queryParameters: rest.isEmpty ? null : rest).toString();
}
