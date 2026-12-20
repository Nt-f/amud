# Custom product pages

App Store Connect → the app → Custom Product Pages → +. Each page here has
its own screenshots, promotional text and keywords. With keywords assigned,
it shows **in place of the default page** when someone searches those words.
Pages are reviewed on their own, without a new app version, but App Store
Connect only offers keywords already in the live version's keyword field.
So: ship a version with the keywords in metadata.md, then assign them here.
Until then you can still submit the pages without keywords, or with any
words the live field already has. Each keyword can belong to only one page.

Screenshots: `pages.json` defines each page's screens (capture link and
caption). On the Mac:

```sh
# 1. A simulator build that reads capture scenes (never a release build)
flutter build ios --simulator --debug --dart-define=AMUD_STORE_SCENES=true
xcrun simctl install "iPhone 18 Pro" build/ios/iphonesimulator/Runner.app
xcrun simctl status_bar "iPhone 18 Pro" override --time 9:41 --dataNetwork wifi --wifiMode active \
  --wifiBars 3 --cellularMode active --cellularBars 4 --batteryState discharging --batteryLevel 100
# 2. Capture and caption a page (repeat for each page, and for iPhone 18 Pro Max as iphone-large)
tool/store/capture_screens.sh "iPhone 18 Pro" primary store/app-store/raw/iphone-6.3/chabad --page chabad
swift tool/store/compose_screenshots.swift iphone BEZEL FONTDIR \
  store/app-store/raw/iphone-6.3/chabad store/app-store/pages/iphone-6.3/chabad store/app-store/pages.json chabad
```

- Scenes set the siddur, language, zmanim opinion and moment (`at`, in the
  Mac's time zone). The location is whatever the simulator's Amud has saved.
- The Torah tab must have Berakhot downloaded, as for the main
  screenshots.
- **iPad:** capture the same pages on the iPad simulator (raw, no captions,
  as `ipad-13/` is now), into `raw/ipad/<page>`.
- Look at each capture before uploading. Check the Gemara page is in the
  page view (tzuras hadaf) and the Omer screens show day 20.

## Ashkenaz

- **Keywords:** ashkenaz
- **Promotional text:** Nusach Ashkenaz in Hebrew and English, with Ya'aleh VeYavo, Hallel and Tachanun shown only on the days they're said. Free, offline, no ads.
- **Screens:** Shacharis · only what's said today · Mincha's jump bar · the Koren text · Birchas Hamazon · zmanim

## Sefard

- **Keywords:** sefard
- **Promotional text:** Nusach Sefard in Hebrew and English, with Ya'aleh VeYavo, Hallel and Tachanun shown only on the days they're said. Free, offline, no ads.
- **Screens:** Shacharis · today · Mincha · Birchas Hamazon · zmanim

## Edot HaMizrach

- **Keywords:** sephardic
- **Promotional text:** Nusach Edot HaMizrach in Hebrew and English, with Ya'ale VeYavo, Hallel and Tachanun shown only on the days they're said. Free, offline, no ads.
- **Screens** (Israeli spelling throughout): Shacharit from Petichat Eliyahu · today · Mincha · Birkat HaMazon · zmanim with candle lighting

## Chabad

- **Keywords:** chabad
- **Promotional text:** Nusach Ari in Hebrew and English, zmanim by the Baal HaTanya, and Tehillim by the day of the month. Free, offline, no ads.
- **Screens:** Mincha in Nusach Ari · zmanim by the Baal HaTanya · today · Tehillim by the day of the month · Birchas Hamazon

## Sefiras HaOmer

- **Keywords:** omer
- **Promotional text:** Tonight's count with its bracha and sefirah, a reminder at nightfall, and the count in its place in Maariv. Free, offline, no ads.
- **Screens** (the night of the 20th day): tonight's count · the Omer card on the home screen · Maariv · the calendar
- Most useful from Pesach to Shavuos. Out of season, Apple still sends
  "omer" searches here, and the screenshots stay accurate.

## Bentcher

- **Keywords:** bentcher
- **Promotional text:** Birchas Hamazon with zimun, for a bris, sheva brachos or pidyon haben, and Me'ein Shalosh built from what you ate. In every nusach. Free, offline.
- **Screens:** Birchas Hamazon · Me'ein Shalosh · the brachos list · Birkat HaMazon in Edot HaMizrach

## Zmanim & Shabbos

- **Keywords:** zmanim, shabbat, shabbos, calendar
- **Promotional text:** Every zman for where you are, by the GRA, Magen Avraham or Baal HaTanya, with candle lighting, havdalah and a full Jewish calendar. Free, offline.
- **Screens** (a Friday): zmanim with candle lighting · the calendar · zmanim by the Baal HaTanya · today

## Not made

- **Koren:** it's an edition of Nusach Ashkenaz, not a nusach of its own,
  and a publisher's name is risky as a search keyword. It appears on the
  Ashkenaz page.
- **Deep links:** a page can open the app straight to a screen (iOS 18+),
  for example `amud://pray/omer` on the Omer page. Optional.
