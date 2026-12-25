import 'package:flutter_test/flutter_test.dart';
import 'package:roqia_altatil/nav.dart';
import 'package:roqia_altatil/services/adhkar_reminders.dart';
import 'package:roqia_altatil/services/notification_service.dart';
import 'package:roqia_altatil/services/prayer_notification_plan.dart';
import 'package:roqia_altatil/services/prayer_reminders.dart';
import 'package:roqia_altatil/services/prayer_times_service.dart';
import 'package:roqia_altatil/utils/hijri.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

void main() {
  tz_data.initializeTimeZones();
  final riyadh = tz.getLocation('Asia/Riyadh');
  setUp(() => SharedPreferences.setMockInitialValues({}));
  const repeatSlots = 9;

  PrayerDay dayFor(DateTime d) => computePrayerDay(
      lat: 21.4225,
      lon: 39.8262,
      date: d,
      method: PrayerMethod.ummAlQura,
      madhab: PrayerMadhab.shafi);

  const off = AdhkarReminderConfig(enabled: false, minutes: 360);
  const all = PrayerReminderConfig(alerts: {
    PrayerKind.fajr,
    PrayerKind.dhuhr,
    PrayerKind.asr,
    PrayerKind.maghrib,
    PrayerKind.isha
  }, afterPrayer: true, kahfFriday: true, sleep: true);

  List<PlannedNotification> plan(
          {required tz.TZDateTime now,
          PrayerReminderConfig cfg = all,
          AdhkarReminderConfig morning = off,
          AdhkarReminderConfig evening = off,
          int budget = 1000}) =>
      planPrayerNotifications(
          now: now,
          dayFor: dayFor,
          cfg: cfg,
          morning: morning,
          evening: evening,
          budget: budget);

  // الجمعة ٢ أكتوبر ٢٠٢٦ — بداية الأسبوع المخطَّط.
  final friday = tz.TZDateTime(riyadh, 2026, 10, 2, 0, 5);

  test('nothing enabled → empty plan', () {
    expect(plan(now: friday, cfg: const PrayerReminderConfig()), isEmpty);
  });

  test('budget 0 or negative → empty; budget caps and keeps the earliest', () {
    expect(plan(now: friday, budget: 0), isEmpty);
    expect(plan(now: friday, budget: -3), isEmpty);
    final adhan = PrayerReminderConfig(alerts: all.alerts);
    final full = plan(now: friday, cfg: adhan);
    final cut = plan(now: friday, cfg: adhan, budget: 10);
    expect(cut.length, 10);
    expect([for (final n in cut) n.id], [for (final n in full.take(10)) n.id]);
  });

  test('الأذكار إشعار واحد متكرر لكل نوع، وباقي الميزانية كله للأذان', () {
    // ميزانية آيفون وكل التذكيرات مفعّلة (كان آخر أذان بعد ٣ أيام ونصف).
    const on = AdhkarReminderConfig(enabled: true, minutes: 360, byPrayer: true);
    final p = plan(now: friday, morning: on, evening: on, budget: 49);
    final repeating =
        p.where((n) => n.repeat != PlannedRepeat.once).toList();
    expect(repeating.length, 9);
    expect(repeating.map((n) => n.id).toSet().length, 9);
    expect(
        repeating.every((n) =>
            n.id >= kRepeatIdBase && n.id < kRepeatIdBase + repeatSlots),
        isTrue);
    final adhan =
        p.where((n) => n.kind == PlannedKind.prayerAlert).toList();
    expect(adhan.length, 40);
    expect(adhan.last.when.difference(friday).inDays, greaterThanOrEqualTo(7));
    expect(p.length, 49);
  });

  test('sorted, all in the future, unique ids, inside the id range', () {
    final p = plan(now: friday);
    for (var i = 1; i < p.length; i++) {
      expect(p[i].when.isBefore(p[i - 1].when), isFalse);
    }
    expect(p.every((n) => n.when.isAfter(friday)), isTrue);
    expect(p.map((n) => n.id).toSet().length, p.length);
    final once = p.where((n) => n.repeat == PlannedRepeat.once);
    expect(
        once.every((n) =>
            n.id >= kPrayerIdBase && n.id < kPrayerIdBase + kPlanDays * 16),
        isTrue);
  });

  test('past times are dropped (now = after Dhuhr)', () {
    final noon = dayFor(DateTime(2026, 10, 2))[PrayerKind.dhuhr];
    final now = tz.TZDateTime.fromMillisecondsSinceEpoch(
        riyadh, noon.add(const Duration(minutes: 1)).millisecondsSinceEpoch);
    final p = plan(
        now: now,
        cfg: const PrayerReminderConfig(
            alerts: {PrayerKind.fajr, PrayerKind.dhuhr}));
    expect(p.first.when.isAfter(now), isTrue);
    expect(
        p.where((n) => n.when.day == 2 && n.title.contains('الفجر')), isEmpty);
  });

  test('Friday: Dhuhr alert is named الجمعة; Kahf only on Fridays', () {
    final p = plan(now: friday);
    expect(p.where((n) => n.kind == PlannedKind.kahf).length, 1); // جمعة واحدة
    final kahf = p.firstWhere((n) => n.kind == PlannedKind.kahf);
    expect(kahf.when.weekday, DateTime.friday);
    expect(kahf.payload, 'kahf');
    final fri = p.firstWhere((n) =>
        n.kind == PlannedKind.prayerAlert &&
        n.when.weekday == DateTime.friday &&
        n.title.contains('الجمعة'));
    expect(fri.title, 'حان وقت صلاة الجمعة');
    final sat = p.firstWhere((n) =>
        n.kind == PlannedKind.prayerAlert &&
        n.when.weekday == DateTime.saturday &&
        n.title.contains('الظهر'));
    expect(sat.title, 'حان وقت صلاة الظهر');
  });

  test('after-prayer fires 30 min after each of the five prayers', () {
    final p =
        plan(now: friday, cfg: const PrayerReminderConfig(afterPrayer: true));
    final d = dayFor(DateTime(2026, 10, 2));
    final firstDay = p.where((n) => n.when.day == 2).toList();
    expect(firstDay.length, 5);
    expect(firstDay.every((n) => n.payload == 'afterprayer'), isTrue);
    expect(
        firstDay.first.when.millisecondsSinceEpoch,
        d[PrayerKind.fajr]
            .add(const Duration(minutes: kAfterPrayerOffsetMin))
            .millisecondsSinceEpoch);
  });

  test('by-prayer adhkar: after Fajr / Asr, clamped before Sunrise / Maghrib',
      () {
    final d = dayFor(DateTime(2026, 10, 2));
    const huge = AdhkarReminderConfig(
        enabled: true, minutes: 360, byPrayer: true, offsetMin: 180);
    final p = plan(
        now: friday,
        cfg: const PrayerReminderConfig(),
        morning: huge,
        evening: huge);
    final m = p.firstWhere(
        (n) => n.kind == PlannedKind.morningAdhkar && n.when.day == 2);
    final e = p.firstWhere(
        (n) => n.kind == PlannedKind.eveningAdhkar && n.when.day == 2);
    expect(
        m.when.millisecondsSinceEpoch,
        d[PrayerKind.sunrise]
            .subtract(const Duration(minutes: 5))
            .millisecondsSinceEpoch);
    expect(
        e.when.millisecondsSinceEpoch,
        d[PrayerKind.maghrib]
            .subtract(const Duration(minutes: 5))
            .millisecondsSinceEpoch);
    expect(m.payload, 'adhkar:morning');
    expect(e.payload, 'adhkar:evening');
  });

  test('by-prayer is ignored while the slot is disabled or not by-prayer', () {
    const fixed = AdhkarReminderConfig(enabled: true, minutes: 360);
    const disabled =
        AdhkarReminderConfig(enabled: false, minutes: 360, byPrayer: true);
    final p = plan(
        now: friday,
        cfg: const PrayerReminderConfig(),
        morning: fixed,
        evening: disabled);
    expect(p, isEmpty);
  });

  group('PrayerRemindersStore', () {
    test('defaults off; round trip; Sunrise is never stored as an alert',
        () async {
      var c = await PrayerRemindersStore.load();
      expect(c.anyEnabled, isFalse);
      await PrayerRemindersStore.save(const PrayerReminderConfig(
          alerts: {PrayerKind.fajr, PrayerKind.sunrise},
          sleep: true,
          afterPrayer: true));
      c = await PrayerRemindersStore.load();
      expect(c.alerts, {PrayerKind.fajr});
      expect((c.sleep, c.afterPrayer, c.kahfFriday), (true, true, false));
    });

    test('corrupt values do not throw', () async {
      SharedPreferences.setMockInitialValues({
        'prayer_alerts': 'fajr',
        'prayer_after_adhkar': 'yes',
        'prayer_sleep_adhkar': 3,
      });
      final c = await PrayerRemindersStore.load();
      expect(c.anyEnabled, isFalse);
    });
  });

  group('AdhkarRemindersStore by-prayer fields', () {
    test('defaults and round trip; offset sanitised', () async {
      var m = await AdhkarRemindersStore.load(AdhkarSlot.morning);
      expect(m.byPrayer, isFalse);
      expect(m.offsetMin, AdhkarRemindersStore.defaultOffsetMinutes);
      await AdhkarRemindersStore.save(AdhkarSlot.morning,
          enabled: true, byPrayer: true, offsetMin: 60);
      m = await AdhkarRemindersStore.load(AdhkarSlot.morning);
      expect((m.enabled, m.byPrayer, m.offsetMin), (true, true, 60));
      SharedPreferences.setMockInitialValues(
          {'adhkar_reminder_morning_offset': 9999});
      m = await AdhkarRemindersStore.load(AdhkarSlot.morning);
      expect(m.offsetMin, AdhkarRemindersStore.defaultOffsetMinutes);
    });
  });

  test('dhikrBudget subtracts prayer notifications and never goes negative',
      () {
    expect(NotificationPlan.dhikrBudget(customCount: 0),
        NotificationService.maxPending - 1);
    expect(
        NotificationPlan.dhikrBudget(
            customCount: 2, adhkarCount: 14, prayerCount: 20),
        NotificationService.maxPending - 1 - 2 - 14 - 20);
    expect(NotificationPlan.dhikrBudget(customCount: 0, prayerCount: 500), 0);
  });

  test('notification payloads route to the right pages', () {
    expect(AppRoutes.fromNotificationPayload('prayer'), '/prayer-times');
    expect(AppRoutes.fromNotificationPayload('afterprayer'), '/after-prayer');
    expect(AppRoutes.fromNotificationPayload('sleep'), '/tahseen');
    expect(AppRoutes.fromNotificationPayload('kahf'),
        '/mushaf/page/${AppRoutes.kKahfPage}');
    expect(AppRoutes.fromNotificationPayload('nope'), isNull);
    expect(AppRoutes.fromNotificationPayload(null), isNull);
  });

  group('khatma reminder', () {
    const cfg = PrayerReminderConfig(khatmaAfter: PrayerKind.fajr);
    List<PlannedNotification> kh({
      bool active = true,
      bool doneToday = false,
      PrayerReminderConfig c = cfg,
    }) =>
        planPrayerNotifications(
          now: friday,
          dayFor: dayFor,
          cfg: c,
          morning: off,
          evening: off,
          budget: 1000,
          khatmaActive: active,
          khatmaDoneToday: doneToday,
        );

    test('one per day, 45 min after the chosen prayer, opens the khatma', () {
      final out = kh();
      expect(out.length, kKhatmaPlanDays);
      expect(out.every((n) => n.kind == PlannedKind.khatma), isTrue);
      expect(out.every((n) => n.payload == 'khatma'), isTrue);
      final fajr = dayFor(DateTime(2026, 10, 2))[PrayerKind.fajr];
      expect(out.first.when.millisecondsSinceEpoch,
          fajr.add(const Duration(minutes: kKhatmaOffsetMin)).millisecondsSinceEpoch);
      expect(AppRoutes.fromNotificationPayload('khatma'), AppRoutes.khatma);
    });

    test('nothing without an active khatma or when disabled', () {
      expect(kh(active: false), isEmpty);
      expect(kh(c: const PrayerReminderConfig()), isEmpty);
    });

    test('a finished wird skips today only', () {
      final out = kh(doneToday: true);
      expect(out.length, kKhatmaPlanDays - 1);
      expect(out.first.when.day, 3);
    });

    test('config round-trips and counts as enabled', () async {
      expect(cfg.anyEnabled, isTrue);
      await PrayerRemindersStore.save(
          const PrayerReminderConfig(khatmaAfter: PrayerKind.isha));
      expect((await PrayerRemindersStore.load()).khatmaAfter, PrayerKind.isha);
      await PrayerRemindersStore.save(const PrayerReminderConfig());
      expect((await PrayerRemindersStore.load()).khatmaAfter, isNull);
    });
  });

  group('رمضان', () {
    PrayerDay abha(DateTime d) => computePrayerDay(
        lat: 18.22,
        lon: 42.51,
        date: d,
        method: PrayerMethod.ummAlQura,
        madhab: PrayerMadhab.shafi);
    List<PlannedNotification> r(tz.TZDateTime now, PrayerReminderConfig cfg,
            {int budget = 1000, bool khatma = false}) =>
        planPrayerNotifications(
            now: now,
            dayFor: abha,
            cfg: cfg,
            morning: off,
            evening: off,
            budget: budget,
            khatmaActive: khatma);
    int ms(DateTime d) => d.millisecondsSinceEpoch;
    // قبل رمضان ١٤٤٨ بيومين، ووسطه.
    final before = tz.TZDateTime(riyadh, 2027, 2, 6, 0, 5);
    final middle = tz.TZDateTime(riyadh, 2027, 2, 15, 0, 5);

    test('لا يرن شيء بين أذان العشاء ونهاية التراويح', () {
      const cfg = PrayerReminderConfig(
          afterPrayer: true, sleep: true, khatmaAfter: PrayerKind.isha);
      final p = r(middle, cfg, khatma: true);
      final isha = abha(DateTime(2027, 2, 15))[PrayerKind.isha];
      final end = isha.add(const Duration(minutes: kTaraweehMin));
      final during = p.where((n) =>
          n.when.isAfter(isha) && n.when.isBefore(end));
      expect(during, isEmpty);
      final sleep = p.firstWhere((n) => n.kind == PlannedKind.sleep);
      expect(ms(sleep.when),
          ms(isha) + kRamadanSleepOffsetMin * 60 * 1000);
      expect(isTaraweehTime(isha, isha: isha, ramadan: true), isTrue);
      expect(isTaraweehTime(end, isha: isha, ramadan: true), isFalse);
      expect(isTaraweehTime(isha, isha: isha, ramadan: false), isFalse);
    });

    test('ميزانية آيفون في رمضان وكل شيء مفعّل: الأذان أسبوع كامل', () {
      const on =
          AdhkarReminderConfig(enabled: true, minutes: 360, byPrayer: true);
      final p = planPrayerNotifications(
          now: middle,
          dayFor: abha,
          cfg: all.copyWith(khatmaAfter: PrayerKind.fajr),
          morning: on,
          evening: on,
          budget: NotificationService.maxPending -
              1 -
              NotificationService.minDhikrWhenEnabled,
          khatmaActive: true);
      final last =
          p.where((n) => n.kind == PlannedKind.prayerAlert).last.when;
      expect(last.difference(middle).inDays, greaterThanOrEqualTo(7));
    });

    test('محاكاة الموسم: من يفتح التطبيق أي يوم لا يرن عليه شيء في التراويح', () {
      const on =
          AdhkarReminderConfig(enabled: true, minutes: 360, byPrayer: true);
      for (var d = 0; d < 40; d++) {
        for (final hour in [0, 9, 21]) {
          final now = tz.TZDateTime(riyadh, 2027, 2, 1 + d, hour, 5);
          final p = planPrayerNotifications(
              now: now,
              dayFor: abha,
              cfg: all.copyWith(khatmaAfter: PrayerKind.isha),
              morning: on,
              evening: on,
              budget: 49,
              khatmaActive: true);
          expect(p.length, lessThanOrEqualTo(49));
          expect(p.map((n) => n.id).toSet().length, p.length, reason: '$now');
          for (final n in p) {
            expect(n.when.isAfter(now), isTrue, reason: '$now ${n.title}');
            // كل ما ليس أذاناً، ومعه تكراره في الأيام الخمسة التالية.
            if (n.isCritical) continue;
            final times = n.repeat == PlannedRepeat.daily ? 5 : 1;
            for (var i = 0; i < times; i++) {
              final day =
                  DateTime(n.when.year, n.when.month, n.when.day + i);
              if (!isRamadanUmmAlQura(day)) continue;
              final isha = abha(day)[PrayerKind.isha];
              final at = tz.TZDateTime(riyadh, day.year, day.month, day.day,
                  n.when.hour, n.when.minute);
              final after =
                  (ms(at) - ms(isha)) / Duration.millisecondsPerMinute;
              // هامش ٣ دقائق: العشاء يتقدم أو يتأخر قليلاً بين يوم ويوم.
              expect(after < 0 || after >= kTaraweehMin - 3, isTrue,
                  reason: 'فُتح $now: ${n.title} بعد العشاء بـ$after د');
            }
          }
        }
      }
    });

    test('قبل رمضان بأيام: المتكرر بعد العشاء مضبوط على وقت رمضان', () {
      const cfg = PrayerReminderConfig(afterPrayer: true, sleep: true);
      final p = r(before, cfg);
      final isha = abha(DateTime(2027, 2, 8))[PrayerKind.isha];
      final after = p.firstWhere((n) => n.title.contains('العشاء'));
      final sleep = p.firstWhere((n) => n.kind == PlannedKind.sleep);
      int hm(DateTime t) => t.hour * 60 + t.minute;
      expect(after.when.day, 6); // لا يتأخر إلى أول رمضان
      final want = tz.TZDateTime.fromMillisecondsSinceEpoch(riyadh, ms(isha));
      expect(hm(after.when), hm(want) + kTaraweehMin);
      expect(hm(sleep.when), hm(want) + kRamadanSleepOffsetMin);
    });

    test('تذكير الرقية اليومي يبتعد عن التراويح في رمضان', () {
      expect(NotificationPlan.ruqyahTime(ramadan: false), (20, 0));
      expect(NotificationPlan.ruqyahTime(ramadan: true), (16, 30));
    });

  });
}
