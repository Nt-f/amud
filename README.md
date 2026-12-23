# Amud

A free siddur that knows what day it is. Amud shows each day's davening the
way it's said: Ya'aleh VeYavo, Hallel, Tachanun and the Omer appear in their
place, and what isn't said today is hidden. Zmanim, a Jewish calendar,
Tehillim, Chumash and the day's learning come with it. It works offline, with no account
and no ads, in English, Hebrew or Yiddish.

**Get it:** [amud.page](https://amud.page) ([בעברית](https://amud.page/he/))
· [web app](https://amud.page/app/)
· [App Store](https://apps.apple.com/us/app/amud-your-siddur-your-nusuch/id6825167853)
· [Google Play](https://play.google.com/store/apps/details?id=page.amud)
· [Windows, Mac, Linux and APK](https://github.com/Nt-f/amud/releases/latest)

---

## What it does

### Davening

- **Four nusachim:** Ashkenaz, Sefard, Edot HaMizrach and Chabad, each with a
  choice of Hebrew versions and translations.
- **The day's text, worked out for you.** Additions and omissions follow the
  date, your location and your minhagim. You can add your own rules under
  Settings → Custom siddur rules.
- **Jump bar.** Each service opens with its key points (Shema, Shemoneh Esrei,
  Hallel, the Torah reading) and what's added today, like Musaf or the day's
  Hoshana.
- **Why today?** The date guide explains each addition and omission. It can
  also show another date without changing the reader's.
- **Explain this line.** Select words in the reader to see the translation,
  a short glossary, sources and verse references.
- **Holidays and seasons:** Hoshanos, Selichos, Chanukah candles, Hakafos and
  the rest, gathered in one place.
- **Print a siddur** for any date: choose the services and languages, then
  print it or save it as a PDF.

### The day

- **Zmanim** by the GRA, Magen Avraham or Baal HaTanya, shown along a
  timeline, with reminders before any zman. You can add your own.
- **A Jewish calendar** with holidays, the parsha, candle lighting, havdalah
  and the Omer, for Israel or chutz la'aretz.
- **Home screen cards** you can arrange and resize: what's next to daven,
  the date, zmanim, quick prayers, daily learning, a nearby minyan, and
  cards you write yourself in JavaScript
  ([guide](skills/js-card/SKILL.md)).
- **Phone widgets:** Today, Next zman, Shabbat, Omer and holidays, and daily
  learning. They work on Android and on the iPhone home and Lock Screens.

### Learning

- **Tehillim** by the month or the week, with Shir shel Yom and your place
  saved.
- **Shnayim Mikra:** the week's parsha an aliyah a day, with Onkelos, Rashi
  and English, downloaded once from Sefaria and kept offline.
- **Daily learning:** Daf Yomi, Mishnah Yomi, Rambam, Kitzur Yomi and more,
  and the Gemara, Mishnah and other sefarim, each opening at its place in
  [OpenScroll](https://openscroll.ink).
- **Shiurim:** kezayis, revi'is, amah and the other measures, by each posek,
  with a converter and the source of each figure.

### Reading

- Hebrew and English side by side, interleaved, or either one alone.
- About 40 Hebrew fonts built in and more to download, with or without
  nikud and trop.
- Ashkenazi spellings (Shabbos, Shacharis) if you prefer them.
- Double-tap for focus mode.

---

## Working on Amud

### Run it

You need Flutter 3.41 (CI's exact version is `FLUTTER_VERSION` in
`.github/workflows/build.yml`).

    flutter pub get
    flutter run -d linux           # or -d chrome
    flutter run --flavor github    # Android: the GitHub APK, which updates itself
    flutter run --flavor play      # Android: the Google Play build
    flutter analyze
    flutter test

### Where things are

| Path | What's there |
| --- | --- |
| `lib/core/` | Settings, theme, routing and translations (`l10n.dart`) |
| `lib/features/` | One folder per screen or area: `home`, `siddur`, `zmanim`, `calendar`, `tehillim`, `torah`, `alerts`, `setup` and more |
| `corpus/siddur/` | The text of the four siddurim, edited by hand ([format](corpus/SCHEMA.md)) |
| `assets/corpus/` | The same text built for the app. Don't edit it: `tool/corpus/build_assets.py` writes it. |
| `packages/siddur_engine/` | Works out a day's service from the corpus and the rules |
| `packages/hebcal/` | A Dart port of Hebcal: dates, holidays, zmanim and learning schedules |
| `assets/rules/rules.json` | Which sections and additions are said on which days |
| `assets/sefaria/` | Other bundled texts and versions (`dart run tool/sefaria_sync.dart`) |
| `android/`, `apple/`, `ios/`, `macos/` | Native code: widgets, shortcuts and device features ([INTEGRATIONS.md](INTEGRATIONS.md)) |
| `landing/` | The website at amud.page, in English and Hebrew (`landing/he/`) |
| `tool/` | Build scripts and the corpus tools |

### Before you send a change

- **Translate every new interface string.** Hebrew and Yiddish go in
  `_strings` in `lib/core/l10n.dart`. Any transliterated word also goes in
  the Ashkenazi spelling map (`_ashkenazi`), with a test.
- **Edit prayer text in `corpus/siddur/`**, never in `assets/corpus/`. Use
  `tool/corpus/edit.py`, then run `fmt.py`, `validate.py` and
  `build_assets.py`, then the engine's tests. Every Hebrew line needs its
  English.
- **Check the layout on a narrow phone**, 360 and 320dp wide with text at
  1.3×. `test/narrow_layout_test.dart` has examples.

The full checklist is in [CLAUDE.md](CLAUDE.md). It's written for AI
assistants, but the rules are the same for people.

### Announcing a feature

Add a `Feature` to `features` in `lib/features/setup/whats_new.dart`, with
the next `id`. New users see it during setup; everyone else gets a one-time
"What's new" card on Home.

---

## Releasing

1. Write the release notes in `release-notes/<version>.md`. The app shows
   them before and after updating.
2. Run **Actions → Publish** on master, or push a tag yourself:

       git tag v0.15.0 && git push origin v0.15.0

GitHub Actions then runs the tests, builds every platform and publishes a
GitHub Release (the in-app updater reads it). It also uploads to Google
Play and TestFlight.

Android signing needs four repository secrets: `SIDDUR_KEYSTORE_BASE64`,
`SIDDUR_KEYSTORE_PASSWORD`, `SIDDUR_KEY_ALIAS` and `SIDDUR_KEY_PASSWORD`.
They must hold the same key as `android/key.properties` (not committed), or
Android won't install one build over another.

## More documentation

| File | About |
| --- | --- |
| [DEPLOY.md](DEPLOY.md) | The website and web app, and the Google Play setup |
| [INTEGRATIONS.md](INTEGRATIONS.md) | Widgets, shortcuts, links and other device features |
| [VOICE.md](VOICE.md) | Offline voice navigation (turned off for now) |
| [ANALYTICS.md](ANALYTICS.md) | Anonymous usage statistics and how to build with them |
| [network.md](network.md) | Every domain the app talks to, and when |
| [corpus/SCHEMA.md](corpus/SCHEMA.md) | The siddur text format |

## License

Amud is free software under the GNU General Public License, version 3
([LICENSE](LICENSE)).

The texts come from [Sefaria](https://www.sefaria.org), and each version
keeps its own license. The licenses are listed in
`assets/sefaria/manifest.json` and in the app under Settings → Licenses &
sources. Hebcal is GPL-2.0-or-later. Font licenses are in `assets/fonts/`.
