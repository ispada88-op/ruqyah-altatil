import 'package:flutter/material.dart';

import 'package:roqia_altatil/nav.dart';

/// ملاحظات الإصدارات التي تظهر في نافذة «الجديد في هذا الإصدار».
///
/// عند كل تحديث: أضف مدخلاً جديداً بمفتاح = `version` في pubspec.yaml
/// (بدون رقم البناء). اختبار `release_notes_test.dart` يفشل إن نسيت —
/// فلا يرى المستخدمون ملاحظات إصدار قديم على أنها «جديد».
class ReleaseEntry {
  final List<(IconData, String)> highlights;

  /// زر اختياري يأخذ المستخدم للميزة الجديدة.
  final String? ctaLabel;
  final String? ctaRoute;
  final IconData ctaIcon;

  const ReleaseEntry({
    required this.highlights,
    this.ctaLabel,
    this.ctaRoute,
    this.ctaIcon = Icons.auto_stories_outlined,
  });
}

const Map<String, ReleaseEntry> kReleaseNotes = {
  '1.1.2': ReleaseEntry(
    highlights: [
      (
        Icons.mosque_outlined,
        'مواقيت السعودية أدق: بحساب تقويم أم القرى نفسه، وتشمل المدن القريبة من الحدود'
      ),
      (
        Icons.notifications_active_outlined,
        'أُصلح توقّف تنبيه الأذان بعد أيام: يتجدد الآن كلما عدت إلى التطبيق'
      ),
      (
        Icons.apps_outlined,
        'أيقونات للوصول السريع في الرئيسية: الرقية والأذكار والتسبيح والقبلة بضغطة'
      ),
      (
        Icons.dark_mode_outlined,
        'تحسينات للوضع الليلي والشاشات الصغيرة وصفحة الرقية الصوتية'
      ),
    ],
    ctaLabel: 'افتح المواقيت',
    ctaRoute: AppRoutes.prayerTimes,
    ctaIcon: Icons.mosque_outlined,
  ),
  '1.1.1': ReleaseEntry(
    highlights: [
      (
        Icons.volume_up_outlined,
        'تنبيه دخول الوقت بصوت الأذان من مؤذني الحرمين، مع زر «جرّب» لسماعه'
      ),
      (
        Icons.verified_outlined,
        'مواقيت مطابقة لجداول الجهات الرسمية في ماليزيا والأردن وإندونيسيا وسنغافورة، وأرقام الأوقات بخط أوضح مع التاريخ الهجري والميلادي'
      ),
      (
        Icons.my_location_outlined,
        'يتحدّث موقعك تلقائياً إذا انتقلت لمدينة أخرى، فتبقى المواقيت لمكانك الحالي'
      ),
    ],
    ctaLabel: 'اختر صوت الأذان',
    ctaRoute: AppRoutes.prayerTimes,
    ctaIcon: Icons.volume_up_outlined,
  ),
  '1.1.0': ReleaseEntry(
    highlights: [
      (
        Icons.dashboard_customize_outlined,
        'ترتيب جديد للتطبيق: المصحف والختمة في قائمة، والرقية (التعطيل وباقي الرقى) في قائمة، والأذكار (حصن المسلم والتحصين) في قائمة، والصلاة في قائمة'
      ),
      (
        Icons.mosque_outlined,
        'مواقيت الصلاة واتجاه القبلة بلا إنترنت، مع اسم مدينتك تلقائياً، والمتبقي للصلاة القادمة والمنقضي على الأذان وتنبيه عند دخول كل وقت'
      ),
      (
        Icons.widgets_outlined,
        'ودجتات للشاشة الرئيسية وشاشة القفل (آيفون): الصلاة القادمة والمتبقي عليها، وأذكار الآن، ووردي اليوم من ختمتك، وإنجاز المداومة'
      ),
      (
        Icons.menu_book_outlined,
        'أذكار بعد الصلاة من حصن المسلم، وتذكير سورة الكهف يوم الجمعة، وتذكير كل ٣ ساعات بآية قصيرة (اختياري: آيات فقط)'
      ),
      (
        Icons.flag_outlined,
        'المصحف: ختمة بورد يومي يتقدّم بقراءتك، وعلامات مرجعية، والبحث في الآيات، وبطاقة آية تشاركها كصورة'
      ),
      (
        Icons.checklist_outlined,
        'برنامج المداومة: مهام يومية نحو ٧ أو ٢١ أو ٤٠ يوماً، وصفحة «ضوابط الرقية الشرعية» بالشروط والأدلة'
      ),
    ],
    ctaLabel: 'افتح مواقيت الصلاة',
    ctaRoute: AppRoutes.prayerTimes,
    ctaIcon: Icons.mosque_outlined,
  ),
  '1.0.6': ReleaseEntry(
    highlights: [
      (
        Icons.wb_twilight_outlined,
        'أذكار الصباح والمساء كاملة من حصن المسلم، بعدّاد لكل ذكر'
      ),
      (
        Icons.auto_stories_outlined,
        'المصحف الشريف كاملاً كما في مصحف المدينة: ٦٠٤ صفحات بخط ورسم مجمع الملك فهد نفسه، مع فهرس السور والأجزاء ومتابعة آخر قراءة'
      ),
      (
        Icons.alarm_add_outlined,
        'تذكير أذكار الصباح والمساء بوقتك المحلي (يفتح الأذكار بالضغط عليه)، وتذكيراتك الخاصة'
      ),
      (
        Icons.calendar_month_outlined,
        'متابعة أيام الرقية: سجّل قراءتك اليومية وتابع استمرارك'
      ),
      (
        Icons.healing_outlined,
        'رقى حسب الحالة: السحر، العين والحسد، الهم والحزن'
      ),
      (
        Icons.label_outlined,
        'اسم التطبيق صار «الرقية الشاملة» بأيقونة جديدة وقائمة أبسط تبدأ بالمصحف. ورقية التعطيل فيه للشيخ فهد القرني'
      ),
    ],
    ctaLabel: 'افتح أذكار الصباح والمساء',
    ctaRoute: AppRoutes.adhkar,
    ctaIcon: Icons.wb_twilight_outlined,
  ),
  '1.0.5': ReleaseEntry(highlights: [
    (
      Icons.schedule_outlined,
      'التذكيرات الآن بتوقيت بلدك أينما كنت، وتذكير الرقية اليومي لا ينقطع حتى لو لم تفتح التطبيق'
    ),
    (
      Icons.mail_outlined,
      'صفحة الاقتراحات: إن لم يوجد تطبيق بريد نحفظ رسالتك وننسخها بدل أن تضيع'
    ),
    (
      Icons.text_fields_outlined,
      'خطوط المصحف والتطبيق مضمّنة — تظهر بشكلها الصحيح حتى بدون إنترنت'
    ),
    (Icons.battery_charging_full_outlined, 'تشغيل صوتي أخف على البطارية'),
  ]),
  '1.0.4': ReleaseEntry(
    highlights: [
      (
        Icons.auto_stories_outlined,
        'قسم جديد: الرقية المستقلة — الفاتحة والمعوذات وآيات وأدعية الشفاء، بعدّاد تكرار لكل فقرة'
      ),
      (
        Icons.share_outlined,
        'إصلاح المشاركة — تعمل الآن بثبات على كل الأجهزة بما فيها iPad'
      ),
      (
        Icons.notifications_active_outlined,
        'إصلاح مفتاح التنبيهات، مع زر «فتح الإعدادات» عند رفض الإذن'
      ),
      (Icons.spellcheck, 'تدقيق النصوص وتحسينات عامة'),
    ],
    ctaLabel: 'استكشف الرقية المستقلة',
    ctaRoute: AppRoutes.generalRuqyah,
  ),
};

/// مقارنة أرقام إصدارات بصيغة x.y.z (يتجاهل رقم البناء بعد +).
int compareVersions(String a, String b) {
  List<int> parse(String v) => v
      .split('+')
      .first
      .split('.')
      .map((p) => int.tryParse(p.trim()) ?? 0)
      .toList();
  final pa = parse(a), pb = parse(b);
  for (var i = 0; i < 3; i++) {
    final x = i < pa.length ? pa[i] : 0;
    final y = i < pb.length ? pb[i] : 0;
    if (x != y) return x.compareTo(y);
  }
  return 0;
}

/// الملاحظات التي لم يرها المستخدم: كل إصدار أحدث من [lastSeen] حتى [current]
/// (الأحدث أولاً). المستخدم الذي قفز من 1.0.3 إلى 1.0.5 يرى الاثنين.
List<MapEntry<String, ReleaseEntry>> unseenReleaseNotes({
  required String? lastSeen,
  required String current,
}) {
  final out = kReleaseNotes.entries.where((e) {
    if (compareVersions(e.key, current) > 0) return false;
    if (lastSeen == null) return compareVersions(e.key, current) == 0;
    return compareVersions(e.key, lastSeen) > 0;
  }).toList()
    ..sort((a, b) => compareVersions(b.key, a.key));
  return out;
}
