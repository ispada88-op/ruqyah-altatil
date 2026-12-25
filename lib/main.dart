import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:roqia_altatil/services/adhan_voices.dart';
import 'package:roqia_altatil/services/audio_player_service.dart';
import 'package:roqia_altatil/services/error_reporter.dart';
import 'package:roqia_altatil/services/khatma_service.dart';
import 'package:roqia_altatil/services/notification_service.dart';
import 'package:roqia_altatil/services/prayer_reminders.dart';
import 'package:roqia_altatil/services/prayer_times_service.dart';
import 'package:roqia_altatil/services/review_service.dart';
import 'package:roqia_altatil/services/umm_al_qura_times.dart';
import 'package:roqia_altatil/services/widget_sync_service.dart';
import 'package:roqia_altatil/theme.dart';
import 'package:roqia_altatil/config/app_identity.dart';
import 'package:roqia_altatil/nav.dart';
import 'package:roqia_altatil/pages/onboarding_page.dart';

Future<void> main() async {
  await ErrorReporter.runGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();

    // الخطوط مضمّنة في assets/google_fonts (تعمل بدون إنترنت) — رخصة OFL تتطلب
    // إرفاق نصها مع الخط، فنسجّله في صفحة التراخيص.
    LicenseRegistry.addLicense(() async* {
      for (final family in const ['Tajawal', 'Amiri', 'NotoNaskhArabic']) {
        final text = await rootBundle.loadString('assets/google_fonts/OFL-$family.txt');
        yield LicenseEntryWithLineBreaks([family], text);
      }
      // خط المصحف ونصه: مجمع الملك فهد — الترخيص يشترط إرفاق نصه مع الخط.
      final kf = await rootBundle.loadString('assets/fonts/kfgqpc/KFGQPC-EULA.txt');
      yield LicenseEntryWithLineBreaks(
          ['KFGQPC HAFS Uthmanic Script (King Fahd Glorious Quran Printing Complex)'], kf);
      // خطوط صفحات المصحف (QCF4) — حقوقها محفوظة للمجمع، تُضمَّن دون تعديل.
      final qcf = await rootBundle.loadString('assets/fonts/qcf4/NOTICE.txt');
      yield LicenseEntryWithLineBreaks(
          ['KFGQPC Hafs page fonts (King Fahd Glorious Quran Printing Complex)'], qcf);
      // معادلة مواقيت أم القرى (ontime-prayer): رخصة MIT تشترط إرفاق نصها.
      yield const LicenseEntryWithLineBreaks(
          ['ontime-prayer (Umm al-Qura prayer times formula)'],
          kUmmAlQuraFormulaLicense);
    });

    // ═══ Edge-to-edge display + transparent system bars (Android) ═══
    // يخلي التطبيق يستخدم كامل الشاشة بدون شريط رمادي فوق/تحت.
    await SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.edgeToEdge,
    );
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark, // light theme default
      statusBarBrightness: Brightness.light,    // iOS
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.dark,
      systemNavigationBarDividerColor: Colors.transparent,
    ));

    // ═══ Background audio init ═══
    try {
      await JustAudioBackground.init(
        androidNotificationChannelId: 'com.ruqyah.altatil.audio',
        androidNotificationChannelName: 'تشغيل الرقية',
        androidNotificationOngoing: true,
        androidShowNotificationBadge: true,
        // أيقونة أحادية اللون: أيقونة التطبيق الملوّنة تظهر دائرة فارغة في الإشعار.
        androidNotificationIcon: 'drawable/ic_stat_notify',
      );
    } catch (e, st) {
      ErrorReporter.report(e, st, context: 'JustAudioBackground.init');
    }

    // ═══ Audio session ═══
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
    } catch (e, st) {
      ErrorReporter.report(e, st, context: 'AudioSession init');
    }

    // ═══ Theme persisted load ═══
    final themeProvider = ThemeProvider();
    await themeProvider.load();

    // ═══ Services ═══
    await PrayerTimesService.instance.load(); // قبل الجدولة: التنبيهات تعتمد عليه
    // مسافر؟ إن ابتعد موقعه المحفوظ نحدّثه من آخر موقع للجهاز (بلا طلب إذن).
    await PrayerTimesService.instance
        .refreshGpsIfMoved()
        .timeout(const Duration(seconds: 2), onTimeout: () => false);
    await NotificationService.instance.initialize();
    await AudioPlayerService.instance.initialize();

    // إعادة جدولة الإشعارات (تغطي 7 أيام فقط) — بدون تعطيل الإقلاع.
    // ignore: discarded_futures
    NotificationService.instance.rescheduleIfEnabled();

    // ignore: discarded_futures
    ReviewService.instance.markSessionStart();
    // لحظة رضا: اكتمال ورد الختمة اليوم → قد تُطلب نافذة التقييم الرسمية.
    KhatmaService.instance.onTodayCompleted = () {
      ReviewService.instance.onPositiveMoment();
      // أُتمّ ورد اليوم: لا يصله تذكير الورد المجدوَل لهذا اليوم.
      NotificationService.instance.reschedule();
    };
    KhatmaService.instance.onPlanChanged =
        () => NotificationService.instance.reschedule();

    // ودجت iOS (الصلاة + وردي اليوم): يدفع لقطة المواقيت والختمة عند كل تغيّر.
    WidgetSyncService.instance.attach();

    runApp(RuqyahApp(themeProvider: themeProvider));

    // الضغط على إشعار (أذكار الصباح/المساء) يفتح الصفحة المناسبة مباشرة.
    void openFromPayload(String payload) {
      final route = AppRoutes.fromNotificationPayload(payload);
      if (route != null) AppRouter.router.go(route);
      // iPhone يقطع صوت الإشعار عند ٣٠ ثانية: فتح إشعار الصلاة يُكمل الأذان.
      if (payload == 'prayer' && defaultTargetPlatform == TargetPlatform.iOS) {
        PrayerRemindersStore.load().then((c) {
          final v = c.adhanVoice;
          if (v != AdhanVoice.none) {
            AudioPlayerService.instance.playAdhan(v.fullAsset, v.label);
          }
        });
      }
    }

    NotificationService.instance.onOpenPayload = openFromPayload;
    final launchPayload = NotificationService.instance.initialPayload;
    if (launchPayload != null) {
      NotificationService.instance.initialPayload = null;
      WidgetsBinding.instance.addPostFrameCallback((_) => openFromPayload(launchPayload));
    }
  });
}

class RuqyahApp extends StatefulWidget {
  final ThemeProvider themeProvider;
  const RuqyahApp({super.key, required this.themeProvider});

  @override
  State<RuqyahApp> createState() => _RuqyahAppState();
}

class _RuqyahAppState extends State<RuqyahApp> with WidgetsBindingObserver {
  bool _isLoading = true;
  bool _showOnboarding = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkOnboarding();
    // مزامنة الـ system UI overlay مع الـ theme الحالي
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncSystemUI());
    // ignore: discarded_futures
    _autoLocate();
  }

  DateTime? _lastAutoLocate;

  /// تحديث الموقع تلقائياً للمسافر: عند فتح التطبيق وعند كل عودة إليه (مرة كل ١٥
  /// دقيقة كحد أقصى). إن تغيّر الموقع تُعاد جدولة التنبيهات لمواقيت المكان الجديد.
  Future<void> _autoLocate() async {
    final last = _lastAutoLocate;
    final now = DateTime.now();
    if (last != null && now.difference(last) < const Duration(minutes: 15)) return;
    _lastAutoLocate = now;
    final moved = await PrayerTimesService.instance.refreshGpsIfMoved(fresh: true);
    if (moved) {
      // ignore: discarded_futures
      NotificationService.instance.rescheduleIfEnabled();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      // ignore: discarded_futures
      _autoLocate();
      // ignore: discarded_futures
      NotificationService.instance.refreshIfStale();
    }
    // عند الدخول والخروج: آخر ورد وآخر مواقيت في الودجت (المقارنة تمنع التكرار).
    if (state == AppLifecycleState.resumed ||
        state == AppLifecycleState.paused) {
      // ignore: discarded_futures
      WidgetSyncService.instance.sync();
    }
  }

  @override
  void didChangePlatformBrightness() {
    super.didChangePlatformBrightness();
    _syncSystemUI();
  }

  void _syncSystemUI() {
    if (!mounted) return;
    // هذا الـ State فوق MaterialApp فلا يوجد MediaQuery هنا (كان يعود دائماً
    // «فاتح» فتختفي أيقونات شريط النظام في الوضع الليلي) — نقرأ نظام التشغيل مباشرة.
    final mode = widget.themeProvider.themeMode;
    final isDark = mode == ThemeMode.dark ||
        (mode == ThemeMode.system &&
            WidgetsBinding.instance.platformDispatcher.platformBrightness ==
                Brightness.dark);
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness:
          isDark ? Brightness.light : Brightness.dark,
      systemNavigationBarDividerColor: Colors.transparent,
    ));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _checkOnboarding() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final onboardingComplete = prefs.getBool('onboarding_complete') ?? false;
      if (!mounted) return;
      setState(() {
        _showOnboarding = !onboardingComplete;
        _isLoading = false;
      });
    } catch (e, st) {
      ErrorReporter.report(e, st, context: '_checkOnboarding');
      if (mounted) {
        setState(() {
          _showOnboarding = false;
          _isLoading = false;
        });
      }
    }
  }

  void _completeOnboarding() {
    setState(() => _showOnboarding = false);
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: widget.themeProvider),
        ChangeNotifierProvider.value(value: AudioPlayerService.instance),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, theme, _) {
          // مزامنة overlay عند تغيير الـ theme من المستخدم
          WidgetsBinding.instance.addPostFrameCallback((_) => _syncSystemUI());

          return MaterialApp.router(
            title: AppIdentity.name,
            debugShowCheckedModeBanner: false,
            theme: lightTheme,
            darkTheme: darkTheme,
            themeMode: theme.themeMode,
            routerConfig: AppRouter.router,
            locale: const Locale('ar', 'SA'),
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: const [
              Locale('ar', 'SA'),
              Locale('en', 'US'),
            ],
            builder: (context, child) {
              if (_isLoading) return _buildSplashScreen();
              if (_showOnboarding) {
                return ErrorBoundary(
                  child: OnboardingPage(onComplete: _completeOnboarding),
                );
              }
              return ErrorBoundary(
                child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: child ?? const SizedBox.shrink(),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildSplashScreen() {
    return Scaffold(
      backgroundColor: AppColors.primaryTeal,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.auto_stories_outlined, size: 50, color: Colors.white),
            ),
            const SizedBox(height: 24),
            Text(
              AppIdentity.name,
              style: AppTextStyles.header(color: Colors.white),
            ),
            const SizedBox(height: 8),
            Text(
              'جاري التحميل...',
              style: AppTextStyles.caption(color: Colors.white70),
            ),
          ],
        ),
      ),
    );
  }
}
