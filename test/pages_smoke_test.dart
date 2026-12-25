import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:roqia_altatil/config/app_identity.dart';
import 'package:provider/provider.dart';
import 'package:roqia_altatil/pages/after_prayer_page.dart';
import 'package:roqia_altatil/pages/audio_roqia_page.dart';
import 'package:roqia_altatil/pages/bookmarks_page.dart';
import 'package:roqia_altatil/pages/feedback_page.dart';
import 'package:roqia_altatil/pages/home_page.dart';
import 'package:roqia_altatil/pages/khatma_page.dart';
import 'package:roqia_altatil/pages/prayer_times_page.dart';
import 'package:roqia_altatil/pages/program_page.dart';
import 'package:roqia_altatil/pages/quran_search_page.dart';
import 'package:roqia_altatil/pages/section_hubs.dart';
import 'package:roqia_altatil/pages/ruqyah_rules_page.dart';
import 'package:roqia_altatil/pages/ruqyah_tracker_page.dart';
import 'package:roqia_altatil/pages/written_roqia_page.dart';
import 'package:roqia_altatil/services/audio_player_service.dart';
import 'package:roqia_altatil/services/bookmarks_service.dart';
import 'package:roqia_altatil/services/khatma_service.dart';
import 'package:roqia_altatil/services/prayer_times_service.dart';
import 'package:roqia_altatil/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// كل الشاشات الجديدة تُبنى بلا استثناءات مع قارئ الشاشة (semantics) وخط ×١٫٣
/// وعرض ضيّق ٣٢٠ — يلتقط تجاوز الحدود وقيم semantics غير الصالحة.
Future<void> _font(String family, String path) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  // خطوط حقيقية: بدونها يرسم الاختبار بخط Ahem (كل حرف مربع بعرض em) فيُظهر
  // تجاوزاً وهمياً. تُحمَّل داخل جسم الاختبار (setUpAll لا يُطبَّق على نصوص
  // google_fonts هنا).
  var fontsLoaded = false;
  Future<void> loadFonts() async {
    if (fontsLoaded) return;
    fontsLoaded = true;
    final flutterRoot = Platform.environment['FLUTTER_ROOT'];
    if (flutterRoot != null) {
      await _font('MaterialIcons',
          '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    }
    for (final (v, f) in [
      ('regular', 'Regular'),
      ('500', 'Medium'),
      ('700', 'Bold')
    ]) {
      await _font('Tajawal_$v', 'assets/google_fonts/Tajawal-$f.ttf');
    }
    await _font('Tajawal_600', 'assets/google_fonts/Tajawal-Bold.ttf');
    await _font('Tajawal_800', 'assets/google_fonts/Tajawal-Bold.ttf');
    await _font('Amiri_regular', 'assets/google_fonts/Amiri-Regular.ttf');
    await _font('Amiri_700', 'assets/google_fonts/Amiri-Bold.ttf');
    await _font('KFGQPCHafs', 'assets/fonts/kfgqpc/hafs.18.ttf');
    await _font('Roboto', 'assets/google_fonts/Tajawal-Regular.ttf');
  }

  // الخدمات المفردة تحفظ future التحميل بين الاختبارات. إن أنشأته صفحة داخل
  // المنطقة الوهمية (initState) بقي أي await عليه داخل runAsync معلّقاً للأبد
  // (اختبار «الختمة» بعد «البرنامج» مثلاً)، فننشئه هنا أولاً في المنطقة الحقيقية.
  Future<void> primeServices(WidgetTester t) async {
    SharedPreferences.setMockInitialValues({});
    await t.runAsync(() async {
      await KhatmaService.instance.ensureLoaded();
      await BookmarksService.instance.ensureLoaded();
    });
  }

  // semantics مفعّلة طوال الاختبار ويُنهى مقبضها قبل التحقق الختامي.
  void smoke(String name, Future<void> Function(WidgetTester) body) =>
      testWidgets(name, (t) async {
        final handle = t.ensureSemantics();
        try {
          await primeServices(t);
          await body(t);
        } finally {
          handle.dispose();
        }
      });

  Future<void> pumpPage(WidgetTester tester, Widget page,
      {bool dark = false, double height = 740, double width = 360}) async {
    await loadFonts();
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(brightness: dark ? Brightness.dark : Brightness.light),
      builder: (c, child) => MediaQuery(
        data:
            MediaQuery.of(c).copyWith(textScaler: const TextScaler.linear(1.3)),
        child: Directionality(textDirection: TextDirection.rtl, child: child!),
      ),
      home: page,
    ));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  }

  void located() {
    SharedPreferences.setMockInitialValues({});
    PrayerTimesService.instance
        .debugSet(lat: 21.4225, lon: 39.8262, label: 'مكة المكرمة');
  }

  smoke('home with a saved city and an active khatma', (t) async {
    located();
    await t.runAsync(() => KhatmaService.instance.start(30));
    await pumpPage(t, const HomePage());
    expect(find.textContaining('الصلاة القادمة'), findsOneWidget);
    expect(find.text('وردك اليوم من القرآن'), findsOneWidget);
  });

  smoke('home without location / khatma, dark', (t) async {
    SharedPreferences.setMockInitialValues({});
    PrayerTimesService.instance.debugSet();
    await t.runAsync(() => KhatmaService.instance.stop());
    await pumpPage(t, const HomePage(), dark: true);
    expect(find.text('حدّد موقعك لمواقيت الصلاة'), findsOneWidget);
    expect(find.text('ابدأ ختمة القرآن'), findsOneWidget);
  });

  for (final dark in [false, true]) {
    smoke('feedback page invites ideas (dark: $dark)', (t) async {
      await pumpPage(t, const FeedbackPage(), dark: dark, height: 1800);
      expect(find.text('بفضل الله ثم اقتراحاتكم'), findsOneWidget);
      expect(find.text('أضفنا مزايا وتحديثات.'), findsOneWidget);
      expect(
          find.text('في حال رغبتكم في مزايا أو إضافات،\nفضلاً الإرسال هنا.'),
          findsOneWidget);
      expect(find.text('اكتب فكرتك أو الميزة التي تتمنى إضافتها...'),
          findsOneWidget);
    });
  }

  smoke('ruqyah hub: تعطيل first, then other ruqyah and follow-up', (t) async {
    located();
    await pumpPage(t, const RuqyahHubPage(), height: 2600);
    expect(find.text('رقية التعطيل'), findsOneWidget);
    expect(find.text('لفضيلة الشيخ فهد القرني'), findsOneWidget);
    expect(find.text('صوتية'), findsOneWidget);
    expect(find.text('مكتوبة'), findsOneWidget);
    expect(find.text('الرقية المستقلة'), findsOneWidget);
    expect(find.text('رقية السحر'), findsOneWidget);
    expect(find.text('برنامج المداومة'), findsOneWidget);
    expect(find.text('ضوابط الرقية الشرعية'), findsOneWidget);
  });

  smoke('adhkar hub: حصن المسلم + التحصين + التسبيح + reminders', (t) async {
    located();
    await pumpPage(t, const AdhkarHubPage(), height: 2600, dark: true);
    expect(find.text('أذكار الصباح والمساء'), findsOneWidget);
    expect(find.text('أذكار بعد الصلاة'), findsOneWidget);
    expect(find.text('أذكار التحصين'), findsOneWidget);
    expect(find.text('عدّاد التسبيح والأدعية'), findsOneWidget);
  });

  smoke('home: quick icons + sadaqa line, no long link lists', (t) async {
    located();
    await pumpPage(t, const HomePage(), height: 2600);
    // الأقسام في الشريط السفلي؛ هنا أكثر ما يُفتح منها بأيقونة واحدة لكل صفحة.
    for (final tile in kHomeTiles) {
      expect(find.text(tile.label), findsOneWidget, reason: tile.label);
    }
    expect(find.text('الختمة'), findsOneWidget);
    expect(find.text('العلامات'), findsOneWidget);
    expect(find.text('البحث'), findsOneWidget);
    expect(find.text(AppIdentity.sadaqaLine), findsOneWidget);
    // بطاقة البسملة: اسم التطبيق ثم نسبة رقية التعطيل للشيخ.
    expect(find.text('الرقية الشاملة والمصحف'), findsOneWidget);
    expect(find.text('ورقية التعطيل عن الشيخ فهد القرني'), findsOneWidget);
  });

  smoke('prayer times page', (t) async {
    located();
    await pumpPage(t, const PrayerTimesPage());
  });

  smoke('khatma page: setup then active', (t) async {
    located();
    await t.runAsync(() => KhatmaService.instance.stop());
    await pumpPage(t, const KhatmaPage());
    expect(find.text('ابدأ الختمة'), findsOneWidget);
    await t.runAsync(() => KhatmaService.instance.start(30));
    await t.pump(const Duration(milliseconds: 300));
    expect(t.takeException(), isNull);
    expect(find.text('وردك اليوم'), findsOneWidget);
  });

  smoke('khatma page: start-from-page card, then the "behind" offer, dark',
      (t) async {
    located();
    await t.runAsync(() => KhatmaService.instance.stop());
    await pumpPage(t, const KhatmaPage(), dark: true);
    expect(find.text('البدء من أول المصحف'), findsOneWidget);
    // خطة أسبوع بدأت قبل ٥ أيام بلا قراءة: الورد قفز فوق ١٫٥ ضعف الوتيرة.
    final fiveDaysAgo = DateTime.now().subtract(const Duration(days: 5));
    await t.runAsync(
        () => KhatmaService.instance.start(7, now: fiveDaysAgo));
    KhatmaService.instance.refresh();
    await t.pump(const Duration(milliseconds: 300));
    expect(t.takeException(), isNull);
    expect(find.text('تأخّرت عن الخطة'), findsOneWidget);
    expect(find.text('مدّد الخطة'), findsOneWidget);
    expect(find.textContaining('نحو'), findsWidgets); // تقسيم الورد على الصلوات
    await t.runAsync(() => KhatmaService.instance.stop());
  });

  smoke('program page', (t) async {
    located();
    await pumpPage(t, const ProgramPage());
    expect(find.text('أذكار الصباح'), findsOneWidget);
  });

  smoke('bookmarks page: empty and with items', (t) async {
    located();
    await pumpPage(t, const BookmarksPage());
    await t.runAsync(() => BookmarksService.instance.toggle(10));
    await t.pump(const Duration(milliseconds: 300));
    expect(t.takeException(), isNull);
    expect(find.text('صفحة ١٠'), findsOneWidget);
  });

  smoke('search page', (t) async {
    located();
    await pumpPage(t, const QuranSearchPage());
  });

  // صفحة واحدة لكل اختبار: إعادة بناء شجرة نصوص أخرى داخل الاختبار نفسه
  // تُسقط assert داخلياً في text_painter (مشكلة بيئة اختبار لا تطبيق).
  smoke('rules page, dark', (t) async {
    located();
    await pumpPage(t, const RuqyahRulesPage(), dark: true);
  });

  smoke('after-prayer page', (t) async {
    located();
    await pumpPage(t, const AfterPrayerPage());
  });

  // أخطاء ظهرت في فحص ٢٠٢٦-١٢-٢٣ بعرض ٣٢٠ وخط ×١٫٣ (آيفون SE بتكبير الشاشة).
  smoke('written ruqyah: the largest reading font keeps surah titles inside',
      (t) async {
    SharedPreferences.setMockInitialValues({'written_font_size': 32.0});
    await pumpPage(t, const WrittenRoqiaPage(), width: 320, height: 6000);
    expect(find.text('طريقة التحريج على النفس'), findsOneWidget);
  });

  smoke('audio ruqyah: the controls row fits a 320 screen', (t) async {
    await pumpPage(
        t,
        ChangeNotifierProvider.value(
            value: AudioPlayerService.instance,
            child: const Scaffold(body: AudioRoqiaPage())),
        width: 320,
        height: 1600);
    expect(find.bySemanticsLabel('رجوع عشر ثوانٍ'), findsOneWidget);
  });

  smoke('tracker, dark: the stat labels are readable', (t) async {
    await pumpPage(t, const RuqyahTrackerPage(), dark: true, width: 320);
    final label = t.widget<Text>(find.text('مجموع الأيام'));
    expect(label.style!.color, AppColors.textOnDarkSecondary);
  });

  smoke('feedback: the send button grows with the text', (t) async {
    await pumpPage(t, const FeedbackPage(), width: 320, height: 1800);
    final text = t.getSize(find.text('إرسال')).height;
    final button = t.getSize(find.byType(ElevatedButton)).height;
    expect(button, greaterThanOrEqualTo(text));
  });
}
