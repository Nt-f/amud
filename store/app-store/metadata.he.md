# App Store listing (he, Hebrew)

App Store Connect → App Information → Localizable Information → add Hebrew.
This is what the Israel storefront shows and searches. The screenshots are
the "he" page in pages.json (Hebrew interface, Hebrew captions).

## Name (30)

עמוד: סידור, זמנים ודף יומי

## Subtitle (30)

כל הנוסחים, לוח ותהילים

## Promotional text (170)

סידור חינמי שעובד בלי אינטרנט ויודע איזה יום היום: יעלה ויבוא, הלל ותחנון מופיעים רק בימים שאומרים אותם. בכל הנוסחים, עם זמני היום.

## Keywords (100)

In order of priority. If App Store Connect counts bytes (Hebrew letters take
2), stop at the line; if it counts characters, the whole list fits:

    תפילה,נוסח,ספרד,אשכנז,שבת,ברכת המזון,גמרא,עומר,חבד
    ─── 100 bytes ───
    ,עדות המזרח,הדלקת נרות,ספירת העומר,משנה,רמבם,לוח שנה

No words from the name or subtitle (סידור, זמנים, דף יומי, לוח, תהילים). Apple
combines them on its own. Both spellings of Chabad's name: Apple doesn't
match חב״ד to חבד, and most people type חבד.

## Description (4000)

עמוד הוא סידור חינמי שעובד בלי אינטרנט ויודע איזה יום היום. יעלה ויבוא, הלל, על הניסים, תחנון וספירת העומר מופיעים רק כשאומרים אותם, כך שמתפללים ישר מהדף בלי לדפדף ובלי לנחש.

סידור
• נוסח אשכנז, ספרד, עדות המזרח וחב״ד, כולם כלולים וכולם בלי אינטרנט
• עברית לבד, או עם תרגום לאנגלית זה לצד זה או שורה אחר שורה
• סרגל לנקודות המרכזיות בשחרית, מנחה וערבית: קריאת שמע, שמונה עשרה, הלל, קריאת התורה
• "למה היום?" מסביר כל תוספת וכל השמטה, ואפשר לראות כל תאריך מראש
• "הכנה למחר" מראה מה משתנה בתפילה של מחר
• ברכת המזון לברית, לשבע ברכות ולפדיון הבן, מעין שלוש, תפילת הדרך, קריאת שמע שעל המיטה ועוד
• הושענות, סליחות, חנוכה, הקפות ושאר תפילות החגים במקום אחד
• כ־40 גופנים עבריים

זמנים ולוח
• כל זמני היום במקום שלך, לפי הגר״א, המגן אברהם או בעל התניא, וגם זמנים משלך
• הדלקת נרות והבדלה
• לוח עברי עם חגים, פרשות ותאריכים עבריים
• תזכורות לפני כל זמן, כמו הדלקת נרות או סוף זמן קריאת שמע

תורה
• שניים מקרא ואחד תרגום: פרשת השבוע, עלייה בכל יום, עם אונקלוס ורש״י
• לימוד יומי: הדף היומי, משנה יומית, רמב״ם, ירושלמי, קיצור יומי, חפץ חיים ועוד, וכל אחד נפתח במקומו ב־OpenScroll, אפליקציית קריאה נפרדת
• תהילים לפי ימי החודש או השבוע, שיר של יום, וההתקדמות נשמרת
• שיעורים: כזית, רביעית, אמה ועוד לפי כל פוסק, עם ממיר ומקורות

מסך הבית שלך
• כרטיסים שמסדרים לבד: התאריך העברי והפרשה, מה משתנה היום, הזמן הבא, ספירת העומר בימי הספירה, תפילות מהירות, חיפוש מניין והערות
• ווידג׳טים, ואפליקציה לשעון אפל עם התאריך, הפרשה והזמן הבא
• ממשק בעברית, באנגלית וביידיש

פרטי ובלי אינטרנט
כל נוסחי הסידור והגופנים מגיעים עם האפליקציה. המיקום המדויק שלך נשאר במכשיר, משמש לחישוב הזמנים ולא נשלח לשום מקום. החומש לשניים מקרא יורד פעם אחת מספריא ומאז עובד בלי אינטרנט.

הטקסטים מספריא; הלוח והזמנים מהסבה מלאה של Hebcal.

## Creative assets

- **Product page header:** the same image as English
  (`creative/header-3840x1646.png`): the mark and the wordmark, no words to
  translate.
- **Search results:** `creative/search-results-he-3840x2560.png`, mirrored
  for Hebrew (the text on the right, the phone on the left). On the Mac,
  after capturing the "he" page:

      swift tool/store/render_creative.swift FONTDIR store/app-store/raw/iphone-6.3/he/01-home.png store/app-store/creative BEZEL he

## What's New

Copy the English text, or leave it in English until a release has Hebrew notes.
