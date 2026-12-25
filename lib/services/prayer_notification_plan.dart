import 'package:timezone/timezone.dart' as tz;

import '../utils/hijri.dart' show isRamadanUmmAlQura;
import 'adhkar_reminders.dart';
import 'prayer_reminders.dart';
import 'prayer_times_service.dart';

enum PlannedKind {
  morningAdhkar,
  eveningAdhkar,
  prayerAlert,
  afterPrayer,
  kahf,
  sleep,
  khatma
}

/// مرة واحدة بموعده، أو يتكرر كل يوم/أسبوع بالساعة نفسها.
enum PlannedRepeat { once, daily, weekly }

/// إشعار واحد مجدوَل بوقت محدد. يُبنى من [planPrayerNotifications].
class PlannedNotification {
  final int id;
  final tz.TZDateTime when;
  final String title;
  final String body;
  final String? payload;
  final PlannedKind kind;
  final PlannedRepeat repeat;
  const PlannedNotification(
      {required this.id,
      required this.when,
      required this.title,
      required this.body,
      required this.kind,
      this.repeat = PlannedRepeat.once,
      this.payload});

  /// يحتاج دقة الدقيقة: دخول الوقت (الباقي أذكار يحتمل نافذة).
  bool get isCritical => kind == PlannedKind.prayerAlert;
}

/// IDs تنبيهات الصلاة: ١٠٠٠ فما فوق، ١٦ خانة لكل يوم — لا تتداخل مع الأذكار
/// الدورية (0..58) ولا المتكررة (500، 600+، 700+، 800+).
const int kPrayerIdBase = 1000;
const int _slotsPerDay = 16;
const int _slotKhatma = 14;

/// IDs التذكيرات المتكررة المرتبطة بالصلاة: ٨٠٠ الصباح، ٨٠١ المساء، ٨٠٢..٨٠٦ بعد كل
/// فريضة، ٨٠٧ الكهف، ٨٠٨ النوم.
const int kRepeatIdBase = 800;

/// كم يوماً نخطّط للأذان (القص بعدها بميزانية المنصة).
const int kPlanDays = 12;

/// ورد الختمة: أيام قليلة فقط، فمن ترك الختمة لا يلاحقه التذكير.
const int kKhatmaPlanDays = 3;

/// بعد أذان كل فريضة بكم دقيقة نذكّر بأذكار ما بعد الصلاة (وصول الإمام + الصلاة).
const int kAfterPrayerOffsetMin = 30;

/// أذكار النوم بعد العشاء بكم دقيقة.
const int kSleepOffsetMin = 45;

/// تذكير ورد الختمة بعد أذان الصلاة المختارة بكم دقيقة (بعد أذكار ما بعد الصلاة
/// بـ٣٠ دقيقة كي لا يتزاحما).
const int kKhatmaOffsetMin = 45;

/// تذكير الكهف الجمعة بعد الشروق بكم دقيقة.
const int kKahfOffsetMin = 20;

/// في رمضان تلي العشاءَ التراويح: لا يرن أي تذكير خلال هذه المدة بعد أذان العشاء.
const int kTaraweehMin = 90;

/// أذكار النوم في رمضان بعد العشاء بكم دقيقة (السهر أطول).
const int kRamadanSleepOffsetMin = 150;

/// قبل رمضان بكم يوم تنتقل التذكيرات المتكررة إلى أوقات رمضان.
const int kRamadanAheadDays = 7;

/// يبني التنبيهات المرتبطة بالصلاة ضمن [budget] (iOS يحتفظ بـ٦٤ إشعاراً فقط):
///
/// - الأذكار والنوم والكهف لا تحتاج دقة الدقيقة، فكل واحد منها إشعار متكرر بساعة
///   أقرب يوم قادم: خانة واحدة بدل خانة لكل يوم، ولا ينقطع إن لم يُفتح التطبيق.
/// - ما بقي من الميزانية كله للأذان (وورد الختمة لأيام قليلة) بموعده الدقيق،
///   الأقرب فالأقرب، حتى [maxDays] يوماً.
///
/// دالة نقية: لا تقرأ ساعة الجهاز ولا تخزيناً — كل شيء مُمرَّر.
List<PlannedNotification> planPrayerNotifications({
  required tz.TZDateTime now,
  required PrayerDay Function(DateTime day) dayFor,
  required PrayerReminderConfig cfg,
  required AdhkarReminderConfig morning,
  required AdhkarReminderConfig evening,
  required int budget,
  int maxDays = kPlanDays,
  bool khatmaActive = false,
  bool khatmaDoneToday = false,
  bool Function(DateTime day) isRamadan = isRamadanUmmAlQura,
}) {
  if (budget <= 0) return const [];

  tz.TZDateTime at(DateTime t) => tz.TZDateTime.fromMillisecondsSinceEpoch(
      now.location, t.millisecondsSinceEpoch);
  DateTime dateAt(int d) => DateTime(now.year, now.month, now.day + d);

  // ─── المتكررة ───
  final repeating = <PlannedNotification>[];
  void addRepeating(int slot, DateTime? Function(DateTime date) time,
      {required String title,
      required String body,
      required String? payload,
      required PlannedKind kind,
      PlannedRepeat repeat = PlannedRepeat.daily}) {
    for (var d = 0; d <= 8; d++) {
      final t = time(dateAt(d));
      if (t == null || !at(t).isAfter(now)) continue;
      repeating.add(PlannedNotification(
          id: kRepeatIdBase + slot,
          when: at(t),
          title: title,
          body: body,
          payload: payload,
          kind: kind,
          repeat: repeat));
      return;
    }
  }

  // الصباح بعد الفجر، مقصوص قبل الشروق بخمس دقائق.
  if (morning.enabled && morning.byPrayer) {
    final (title, body) = AdhkarRemindersStore.message(AdhkarSlot.morning);
    addRepeating(0, (date) {
      final day = dayFor(date);
      return _earlier(
          day[PrayerKind.fajr].add(Duration(minutes: morning.offsetMin)),
          day[PrayerKind.sunrise].subtract(const Duration(minutes: 5)));
    },
        title: title,
        body: body,
        payload: AdhkarRemindersStore.payload(AdhkarSlot.morning),
        kind: PlannedKind.morningAdhkar);
  }
  // المساء بعد العصر، مقصوص قبل المغرب بخمس دقائق.
  if (evening.enabled && evening.byPrayer) {
    final (title, body) = AdhkarRemindersStore.message(AdhkarSlot.evening);
    addRepeating(1, (date) {
      final day = dayFor(date);
      return _earlier(
          day[PrayerKind.asr].add(Duration(minutes: evening.offsetMin)),
          day[PrayerKind.maghrib].subtract(const Duration(minutes: 5)));
    },
        title: title,
        body: body,
        payload: AdhkarRemindersStore.payload(AdhkarSlot.evening),
        kind: PlannedKind.eveningAdhkar);
  }

  final prayers = [
    for (final k in PrayerKind.values)
      if (k.isPrayer) k
  ];
  // المتكرر المرتبط بالعشاء يُضبط على رمضان قبل دخوله بأسبوع: من لم يفتح التطبيق
  // أول الشهر لا يرن عليه شيء في التراويح.
  DateTime afterIsha(DateTime date, int normal, int inRamadan) {
    for (var i = 0; i <= kRamadanAheadDays; i++) {
      final r = DateTime(date.year, date.month, date.day + i);
      if (!isRamadan(r)) continue;
      final t = dayFor(r)[PrayerKind.isha].add(Duration(minutes: inRamadan));
      return DateTime(t.year, t.month, t.day - i, t.hour, t.minute);
    }
    return dayFor(date)[PrayerKind.isha].add(Duration(minutes: normal));
  }

  if (cfg.afterPrayer) {
    for (var i = 0; i < prayers.length; i++) {
      final k = prayers[i];
      addRepeating(
          2 + i,
          (date) => k == PrayerKind.isha
              ? afterIsha(date, kAfterPrayerOffsetMin, kTaraweehMin)
              : dayFor(date)[k]
                  .add(const Duration(minutes: kAfterPrayerOffsetMin)),
          // الظهر بلا اسم: الإشعار نفسه يصل يوم الجمعة.
          title: k == PrayerKind.dhuhr
              ? 'أذكار بعد الصلاة'
              : 'أذكار بعد صلاة ${k.label}',
          body: 'لا تنسَ أذكار ما بعد الصلاة — اضغط لتقرأها.',
          payload: 'afterprayer',
          kind: PlannedKind.afterPrayer);
    }
  }
  if (cfg.kahfFriday) {
    addRepeating(
        7,
        (date) => date.weekday == DateTime.friday
            ? dayFor(date)[PrayerKind.sunrise]
                .add(const Duration(minutes: kKahfOffsetMin))
            : null,
        title: 'سورة الكهف 📖',
        body: 'اليوم الجمعة — اضغط لقراءة سورة الكهف.',
        payload: 'kahf',
        kind: PlannedKind.kahf,
        repeat: PlannedRepeat.weekly);
  }
  if (cfg.sleep) {
    addRepeating(
        8, (date) => afterIsha(date, kSleepOffsetMin, kRamadanSleepOffsetMin),
        title: 'أذكار النوم 🌙',
        body: 'قبل أن تنام: اضغط لقراءة أذكار التحصين.',
        payload: 'sleep',
        kind: PlannedKind.sleep);
  }

  // ─── بموعدها الدقيق ───
  final once = <PlannedNotification>[];
  void addOnce(int d, int slot, DateTime t,
      {required String title,
      required String body,
      required String payload,
      required PlannedKind kind}) {
    final when = at(t);
    if (!when.isAfter(now)) return;
    once.add(PlannedNotification(
        id: kPrayerIdBase + d * _slotsPerDay + slot,
        when: when,
        title: title,
        body: body,
        payload: payload,
        kind: kind));
  }

  final kh = cfg.khatmaAfter;
  for (var d = 0; d < maxDays; d++) {
    final date = dateAt(d);
    final day = dayFor(date);
    final ramadan = isRamadan(date);

    for (var i = 0; i < prayers.length; i++) {
      final k = prayers[i];
      if (!cfg.alerts.contains(k)) continue;
      addOnce(d, 2 + i, day[k],
          title: 'حان وقت صلاة ${_nameOn(k, date)}',
          body: 'دخل وقت الصلاة حسب موقعك. تقبّل الله منك.',
          payload: 'prayer',
          kind: PlannedKind.prayerAlert);
    }
    // ورد الختمة: فقط مع ختمة جارية، ولا تذكير لليوم إن أُتمّ ورده.
    if (kh != null &&
        khatmaActive &&
        d < kKhatmaPlanDays &&
        !(d == 0 && khatmaDoneToday)) {
      final late = kh == PrayerKind.isha && ramadan ? kTaraweehMin : 0;
      addOnce(d, _slotKhatma,
          day[kh].add(Duration(minutes: kKhatmaOffsetMin + late)),
          title: 'ورد الختمة 📖',
          body: 'حان وقت وردك اليوم — اضغط لتكمله.',
          payload: 'khatma',
          kind: PlannedKind.khatma);
    }
  }

  int byTime(PlannedNotification a, PlannedNotification b) =>
      a.when.compareTo(b.when);
  once.sort(byTime);
  repeating.sort(byTime);
  final fixed = repeating.take(budget).toList();
  return [...fixed, ...once.take(budget - fixed.length)]..sort(byTime);
}

String _nameOn(PrayerKind k, DateTime date) =>
    k == PrayerKind.dhuhr && date.weekday == DateTime.friday
        ? 'الجمعة'
        : k.label;

/// نافذة العشاء والتراويح في رمضان: لا أذكار دورية فيها.
bool isTaraweehTime(DateTime t,
    {required DateTime isha, required bool ramadan}) {
  if (!ramadan) return false;
  return !t.isBefore(isha) &&
      t.isBefore(isha.add(const Duration(minutes: kTaraweehMin)));
}

DateTime _earlier(DateTime a, DateTime b) => a.isAfter(b) ? b : a;
