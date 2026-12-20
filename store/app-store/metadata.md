# App Store listing (en-US)

Paste each field into App Store Connect. Character counts are under Apple's limits.

## Name (30)

Amud: Siddur, Zmanim, Daf Yomi

## Subtitle (30)

Jewish prayer, Tehillim, Luach

## Promotional text (170; changes without a new version, not searched)

Until Chanukah ends (December 12, 2026):

Chanukah starts Friday night, December 4. Amud adds Al HaNissim and Hallel on the right days and shows candle lighting for where you are, Friday's early lighting too.

After:

The Gemara page view now sets each amud line for line as the Vilna Shas prints it. Search finds a daf, a perek or a prayer by its words.

## Keywords (100 bytes, comma-separated, no spaces after commas)

tefillah,nusach,ashkenaz,sefard,sephardic,chabad,shabbat,shabbos,bentcher,omer,calendar,zmanim

(94 bytes.) Apple combines these with the name and subtitle, so their words
aren't repeated here, except "zmanim". A custom product page can only be
given keywords from this field (custom-pages.md), and the Zmanim page needs
it.

## Description (4000)

Amud is a free, offline siddur that follows the day. Ya'aleh VeYavo, Hallel, Al HaNissim, Tachanun and the Omer show only when they're said, so you daven from the page without flipping or guessing.

SIDDUR
• Ashkenaz, Sefard, Edot HaMizrach and Chabad, all included and all offline
• Hebrew and English side by side, line by line, or alone
• A bar of the key points in Shacharis, Mincha and Maariv: Shema, Shemoneh Esrei, Hallel, the Torah reading
• "Why today?" explains every addition and omission, and lets you preview any date
• "Prepare for tomorrow" shows what changes in the next day's davening
• Birchas Hamazon for a bris, sheva brachos or pidyon haben, Me'ein Shalosh, Tefillas HaDerech, Krias Shema al HaMitah and more
• Hoshanos, Selichos, Chanukah, Hakafos and other holiday tefillos in one place
• About 40 Hebrew fonts, and Ashkenazi spelling for English (Shabbos, Shacharis) if you want it

ZMANIM AND CALENDAR
• Every zman for where you are, by the GRA, Magen Avraham or Baal HaTanya, with your own custom zmanim
• Candle lighting and havdalah
• A Jewish calendar with Yamim Tovim, parshiyos and Hebrew dates
• Reminders before any zman, like candle lighting or the latest Shema

TORAH
• The Gemara page as the Vilna Shas prints it, with Rashi and Tosafos, or elucidated in English, side by side, phrase by phrase or word by word
• Mishnah with Bartenura, and the Kitzur Shulchan Aruch with today's Kitzur Yomi
• Daily learning: Daf Yomi, Mishnah Yomi, Rambam, Yerushalmi, Chofetz Chaim and more
• Tehillim by the month or the week, Shir shel Yom, and your progress saved
• Shiurim: kezayis, revi'is, amah and the rest by each posek, with a converter and sources

YOUR HOME SCREEN
• A dashboard of cards you arrange: the Hebrew date and parsha, what changes today, the next zman, Sefirat HaOmer while it's counted, quick prayers, a minyan finder and notes
• Widgets, and an Apple Watch app with the date, the parsha and the next zman
• English, Hebrew and Yiddish interface

PRIVATE AND OFFLINE
Every siddur text and font ships with the app. Your exact location stays on the device, where it works out zmanim, and is never sent. Torah books are a one-time download from Sefaria and then work offline.

Texts come from Sefaria; the calendar and zmanim from a full port of Hebcal.

## What's New in This Version (4000), 0.11.0

• The Gemara page view sets each amud line for line as the Vilna Shas prints it, where the line maps are ready.
• Search finds a masechta or daf by number ("Berachos 2a", "ברכות ב:"), a perek of Mishnah ("Avos 3"), and prayer text by its words.
• Editing Home shows the cards as they look, with a live preview of each card's settings.
• The Torah tab has a Download everything button.
• Learning progress, Shnayim Mikra and Tehillim can sync between devices.
• iOS: San Francisco text at Apple's sizes, the glass tab bar on iOS 26, native alerts.
• Fixed: the siddur's compass now points east; Kaddish headings in Koren, Sefard and Edot HaMizrach are grouped correctly; "The chazzan says:" no longer appears twice.

## URLs

- Support URL: https://amud.page  (contact: info@amud.page)
- Marketing URL: https://amud.page
- Privacy Policy URL: https://amud.page/privacy/

## Category

- Primary: Reference
- Secondary: Lifestyle

## Age rating

4+ (no objectionable content). "Unrestricted web access": No, unless JavaScript cards that fetch from the web count. Check that answer against the custom-card feature before submitting.

## Copyright

2026 Amud

## Assets in this folder

| Folder | Size | Slot in App Store Connect |
|---|---|---|
| `iphone-6.3/` | 1206×2622 | iPhone with Dynamic Island (medium display): **required**; iPhone 18 Pro, 17, 16 and the like |
| `iphone-6.9/` | 1320×2868 | iPhone with Dynamic Island (large display): iPhone 18 Pro Max, Air, Plus |
| `ipad-13/` | 2064×2752 | iPad 13" Display (used for all smaller iPads) |
| `watch/` | 422×514 | Apple Watch Ultra (used for all watch sizes) |
| `raw/` | as captured | The same screens without captions, if you'd rather upload plain ones |
| `icon-1024.png` | 1024×1024, no alpha | App Store icon (Xcode also takes it from the asset catalog) |
| `creative/header-3840x1646.png` | 3840×1646 (21:9), no alpha | Creative Assets → Product page header (the banner) |
| `creative/search-results-3840x2560.png` | 3840×2560 (3:2), no alpha | Creative Assets → Search results (the listing graphic) |

The two creative assets follow Apple's Forest Explorer examples and keep their key art inside the safe areas of Apple's templates (header: the centred 1640×656; search results: the centred 2160×1024). `tool/store/render_creative.swift` redraws them; its first lines say how.

App Store Connect takes up to 10 screenshots per device; the first three show in search results.

The iPhone screenshots follow Apple's marketing guidelines (developer.apple.com/app-store/marketing/guidelines): the app as it runs, in Apple's own bezel (Apple Design Resources → Product Bezels, iPhone 18 Pro and Pro Max) used as is, with no shadow, cropping or tilt, and a status bar with full signal, Wi-Fi and battery. To redo them: `tool/store/capture_screens.sh` captures each screen on a simulator, and `tool/store/compose_screenshots.swift` adds the caption and bezel; each says how at its top.
