# App Store ASO plan (2026-11-27)

The live listing doesn't match `metadata.md`. The live name is "Amud: Your
Siddur, Your Nusuch", and there is no subtitle, no promotional text and only 6
screenshots. Everything below was counted with `wc -c`.

## Where Amud ranks now (US, iTunes Search API, 2026-11-27)

The API approximates the store's search; it isn't the same ranking.

| Term | Amud's rank | Who's on top |
|---|---|---|
| siddur | 29 | Siddur + Tehilim Anywhere, Siddur Torah Ohr, YidKit (1485 ratings) |
| siddur app | 35 | |
| hebrew siddur | 33 | |
| sefard siddur | 11 | |
| nusach | 70 | |
| nusuch | **1** | nobody searches this spelling |
| zmanim | not in 166 | MyZmanim, Ultimate Zmanim, Hebrew Calendar (11k ratings) |
| daf yomi | 124 | Lakewood Daf Yomi, All Daf, TorahAnytime |
| tehillim, jewish prayer, birkat hamazon, edot hamizrach | not ranked | |

The name is spent on "Your … Your Nusuch", the one word only Amud uses. Apple
doesn't index the description, so zmanim, daf yomi and tehillim, though
written there, earn nothing.

## 1. Today, with no new version: promotional text (170, not indexed, for conversion)

    Chanukah starts Friday night, December 4. Amud adds Al HaNissim and Hallel on the right days and shows candle lighting for where you are, Friday's early lighting too.

(166) Replace it after Chanukah, for example with the line from `metadata.md`
about the Gemara page.

## 2. Next version: name, subtitle, keywords (all indexed; no word repeated across them; now in metadata.md)

| Field | Text | Length |
|---|---|---|
| Name (30) | `Amud: Siddur, Zmanim, Daf Yomi` | 30 |
| Subtitle (30) | `Jewish prayer, Tehillim, Luach` | 30 |
| Keywords (100 bytes) | `tefillah,nusach,ashkenaz,sefard,sephardic,chabad,shabbat,shabbos,bentcher,omer,calendar,zmanim` | 94 |

- Apple combines words across the three fields, so this covers "siddur
  chabad", "shabbat zmanim", "jewish calendar", "hebrew calendar", "daf yomi
  gemara", "jewish prayer" and the rest.
- Both spellings are in: shabbat and shabbos. A spelling that's left out
  doesn't match.
- Left out on purpose: names of other siddurim or publishers, which Apple
  rejects and the repo rule forbids. "Koren" stays in the description only.
  Words already in the name are also left out ("siddur", "zmanim").
- "Nusuch" is dropped. If the brand wording matters to you, it goes back in
  the subtitle ("Every nusach: …"), not the name.
- Update `metadata.md` to match once you choose.

## 3. Custom product pages

Done: see custom-pages.md (the App Store Connect text) and pages.json (the
screens and captions). There are pages for Ashkenaz, Sefard, Edot HaMizrach,
Chabad, the Omer, the bentcher and zmanim.

## 4. More keyword fields from localizations (no new version)

- **Hebrew (he)**, for the Israel storefront: see metadata.he.md. Its
  screenshots are the "he" page in pages.json.
- **Spanish (Mexico)**. ASO tools widely report that the US storefront also
  indexes it, but Apple doesn't document this. It gives a second 100-byte
  field: put the leftovers there (davening, mishnah, kaddish, minyan,
  candle, ashkenaz, psalms). Check after a week whether Amud ranks for one of
  them in the US.
- **English (UK, Canada, Australia)** are each indexed in their own
  storefront. Copy en-US for now.

## Not keywords, but bigger than keywords

- **Ratings.** Done: the app asks with the system's rating sheet, only
  after finishing some learning (the day's daf, a perek, Tehillim, an aliyah
  of Shnayim Mikra). It waits until the third finish, a week after first use,
  and four months between asks. Never in the siddur. See
  lib/core/review_prompt.dart.
- **Privacy wording.** Done, in metadata.md and metadata.he.md.
- **Screenshots.** 9 are ready in the repo; 6 are live. Upload all 9.
- **Category.** Reference, with Lifestyle as the secondary. Many of the
  siddur apps are also in Reference; that's fine.
