# الرقية الشاملة والمصحف الشريف — Ruqyah & Quran

**4,600+ downloads since launch (Mar 2026) · 13,000+ update installs in the last 6 months · ⭐ 5.0 on the App Store · free · no ads · no account · works offline**

Users in Saudi Arabia, Libya, Egypt and the United States.

[**Download on the App Store →**](https://apps.apple.com/sa/app/id6760603658)

A Flutter app, live on the App Store (iOS), that brings the Quran, ruqyah, adhkar and prayer times together in one calm, ad-free app. I designed, built and released it alone, from the first line of code to the store listing. The App Store version is 1.1.1.

## Features
- **Madinah Mushaf reader:** all 604 pages, laid out exactly like the printed King Fahd Complex mushaf with its official per-page fonts. It includes a khatma (completion) planner, bookmarks and full-text Quran search.
- **Ruqyah:** *Ruqyah Al-Ta'til* by Sheikh Fahd Al-Qarni, in audio and written form. Also general ruqyah recited by Sheikh Maher Al-Muaiqly and Sheikh Saad Al-Ghamdi, ruqyah by condition, and a follow-up program.
- **Adhkar:** Hisn al-Muslim morning, evening and after-prayer adhkar, a tasbih counter, and reminders that respect sleep hours.
- **Prayer times & Qibla:** calculated on the device with `adhan`, so no internet is needed. Your location never leaves the phone.
- **iOS widgets (WidgetKit):** prayer ring, *adhkar now*, today's wird and a streak widget. They also run on the Lock Screen.
- **Background audio** with lock-screen controls, dark mode and full RTL Arabic UI.

## Engineering
- **Quran text integrity:** every Quranic string is generated from the official King Fahd Complex data and pinned by SHA-256. CI checks it byte for byte (`scripts/verify_quran.py`), and no verse is ever typed by hand.
- **CI/CD on GitHub Actions:**
  - analyze and test run on every push
  - a widget/Swift contract check
  - pushing a tag ships an IPA to TestFlight
- **Code:** about 17.5K lines of Dart plus a native Swift widget extension, with 28 test files.
- **Stack:** Flutter · Provider · go_router · just_audio · flutter_local_notifications · adhan · WidgetKit (Swift)

## Run
```bash
flutter pub get
flutter run
flutter test
```

---

## بالعربي
تطبيق مجاني بلا إعلانات وبلا تسجيل. يجمع المصحف الشريف برسم مصحف المدينة، ورقية التعطيل لفضيلة الشيخ فهد القرني، والرقية الشرعية بصوت الشيخ ماهر المعيقلي والشيخ سعد الغامدي، وأذكار حصن المسلم، ومواقيت الصلاة والقبلة. ويعمل بدون إنترنت.
شارك التطبيق صدقةً جارية 🤍

© 2026 Khalid Sahhari
