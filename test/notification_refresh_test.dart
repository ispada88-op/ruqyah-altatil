import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqia_altatil/services/notification_service.dart';
import 'package:roqia_altatil/utils/app_clock.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// iPhone يُبقي التطبيق في الذاكرة أياماً: بلا تجديد عند العودة تنتهي خطة الأذان
/// (نحو أسبوع) رغم فتح التطبيق كل يوم.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('العودة إلى التطبيق تجدّد الخطة إن قدُمت، ولا تعيدها بلا داعٍ', () async {
    SharedPreferences.setMockInitialValues({});
    var built = 0;
    var zone = 'Asia/Riyadh';
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
        const MethodChannel('dexterous.com/flutter/local_notifications'),
        (call) async {
      if (call.method == 'cancelAll') built++;
      return call.method == 'initialize' ? true : null;
    });
    messenger.setMockMethodCallHandler(
        const MethodChannel('flutter_timezone'), (_) async => zone);
    var now = DateTime(2027, 2, 10, 9);
    appClock = () => now;
    addTearDown(() => appClock = DateTime.now);
    final service = NotificationService.instance;

    await service.refreshIfStale();
    expect(built, 1, reason: 'لا خطة بعد');

    now = DateTime(2027, 2, 10, 14, 59);
    await service.refreshIfStale();
    expect(built, 1, reason: 'الخطة حديثة');

    now = DateTime(2027, 2, 10, 15);
    await service.refreshIfStale();
    expect(built, 2, reason: 'مضت ٦ ساعات');

    now = DateTime(2027, 2, 11, 0, 5);
    await service.refreshIfStale();
    expect(built, 3, reason: 'يوم جديد');

    zone = 'Africa/Cairo';
    await service.refreshIfStale();
    expect(built, 4, reason: 'سافر إلى منطقة زمنية أخرى');
    expect(service.timeZoneName, 'Africa/Cairo');

    now = DateTime(2027, 2, 9, 12);
    await service.refreshIfStale();
    expect(built, 5, reason: 'عادت ساعة الجهاز إلى الخلف');
  });
}
