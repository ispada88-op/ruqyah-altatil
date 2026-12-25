// أوقات تقويم أم القرى الرسمي (ummulqura.org.sa) بالدقيقة، بلا إنترنت وبلا حزم.
//
// منقول ومختصر عن «على وقتها» https://github.com/tswq-dev/ontime-prayer
// (ports/dart/lib/umm_al_qura.dart، الإصدار 70dce40، رخصة MIT في [kUmmAlQuraFormulaLicense]). إعادة بناء لمعادلة
// الموقع الرسمي من أوقاته المنشورة، وليست كود مدينة الملك عبدالعزيز (KACST).
//
// ما تغيّر عن الأصل: المخرجات دقائق لا نصوص، ومعامل ظل العصر للحنفية، وحُذف ما لا
// يستعمله التطبيق (ما قبل سنة ٢٠٠٠، وقاعدة الفجر فوق خط عرض ٤٨°، وتقريب إحداثيات
// الموقع). الحساب نفسه والجداول كما هي. الفحص: test/umm_al_qura_official_test.dart

import 'dart:math' as math;

/// نص رخصة المصدر الأصلي (MIT): يبقى في الكود ويُعرض في صفحة التراخيص.
const String kUmmAlQuraFormulaLicense = '''
MIT License

Copyright (c) 2026 tswq-dev

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
''';

/// أوقات يوم واحد بالدقائق من منتصف ليل المنطقة الزمنية المطلوبة. قد يكون الفجر
/// سالباً أو العشاء فوق ١٤٤٠ إن بعُدت المنطقة عن خط الطول.
class UmmAlQuraDay {
  final int fajr, sunrise, dhuhr, asr, maghrib, isha;

  /// وقت صلاة العيد في التقويم الرسمي (ارتفاع الشمس ٤٫٢°).
  final int eid;
  const UmmAlQuraDay({
    required this.fajr,
    required this.sunrise,
    required this.dhuhr,
    required this.asr,
    required this.maghrib,
    required this.isha,
    required this.eid,
  });
}

/// أوقات أم القرى ليوم ميلادي وإحداثيات، بمنطقة زمنية [zone] بالساعات (السعودية ٣).
/// [shadow] ظل العصر: ١ للجمهور و٢ للحنفية. null إن لم تطلع الشمس أو لم تغب.
UmmAlQuraDay? ummAlQuraDay(
  DateTime date,
  double lat,
  double lon, {
  int zone = 3,
  bool ramadan = false,
  double shadow = 1,
}) {
  final a = _dayAstro(date, lon, zone.toDouble());
  final h0 = _altitudeHourAngle(_sunAlt, lat, a.delta[1]);
  if (h0.isNaN) return null;
  var rise = a.m0 - h0 / 360;
  if (rise < 0) rise += 1;
  var set = a.m0 + h0 / 360;
  if (set >= 1) set -= 1;
  final r = _newton(a, lat, rise), s = _newton(a, lat, set);
  if (r == null || s == null) return null;
  final sunrise = _intoDay(_seconds(a, r) + _sunriseOff);
  final maghrib = _intoDay(_seconds(a, s));

  // الفجر والعصر والعيد: ميل الشمس عند منتصف الليل التالي (هكذا يحسبها الموقع).
  final dec = a.delta[2];
  final fajrH = _altitudeHourAngle(_fajrAlt, lat, dec);
  final asrAlt =
      math.atan(1 / (shadow + math.tan((lat - dec).abs() * _d2r))) * _r2d;
  final asrH = _altitudeHourAngle(asrAlt, lat, dec);
  final eidH = _altitudeHourAngle(_eidAlt, lat, dec);
  if (fajrH.isNaN || asrH.isNaN) return null;
  return UmmAlQuraDay(
    fajr: _up(_seconds(a, a.transit - fajrH / 360)),
    sunrise: _down(sunrise),
    dhuhr: _up(_seconds(a, a.transit)),
    asr: _up(_seconds(a, a.transit + asrH / 360)),
    maghrib: _up(maghrib),
    isha: _up(maghrib + (ramadan ? 7200 : 5400)),
    eid: eidH.isNaN
        ? _down(sunrise + 900)
        : _up(_seconds(a, a.transit - eidH / 360)),
  );
}

// التقويم يقطع كسور الثانية ثم يقرّب الشروق للأسفل وغيره للأعلى.
int _up(double s) => (s.truncate() + 59) ~/ 60;
int _down(double s) => s.truncate() ~/ 60;

const double _d2r = math.pi / 180, _r2d = 180 / math.pi;
const double _gmstOff = 0.146457 / 3600, _epsOff = -0.039131 / 3600;
const double _sunriseOff = 0.0032001;
const double _sunAlt = -0.8333, _fajrAlt = -18.5, _eidAlt = 4.2;

class _Astro {
  final double lon, dT, err, nu;
  final List<double> alpha, delta;
  double m0 = 0, transit = 0;
  _Astro(this.lon, this.dT, this.err, this.nu, this.alpha, this.delta);

  double hourAngle(double m) => _limit180(
      nu + 360.985647 * m + lon - _interpolate(alpha, m + dT / 86400));
}

double _limitDeg(double x) {
  final t = x / 360;
  return 360 * (t - t.floorToDouble());
}

double _limit180(double x) {
  final l = _limitDeg(x);
  return l > 180 ? l - 360 : l;
}

double _intoDay(double s) =>
    s < 0 ? s + 86400 : (s >= 86400 ? s - 86400 : s);
double _seconds(_Astro a, double m) => m * 86400 + a.err;

double _julianDay(double year, double month, double day, double tz) {
  final dayDecimal = day + (-tz) / 24;
  if (month < 3) {
    month += 12;
    year--;
  }
  final a = (year / 100).truncateToDouble();
  return (365.25 * (year + 4716)).truncateToDouble() +
      (30.6001 * (month + 1)).truncateToDouble() +
      dayDecimal -
      1524.5 +
      (2 - a + (a / 4).truncateToDouble());
}

double _series(List<List<List<double>>> terms, double tau) {
  var sum = 0.0;
  for (var i = 0; i < terms.length; i++) {
    var s = 0.0;
    for (final t in terms[i]) {
      s += t[0] * math.cos(t[1] + t[2] * tau);
    }
    sum += s * math.pow(tau, i).toDouble();
  }
  return sum;
}

/// المطلع المستقيم والميل للشمس بالدرجات.
(double, double) _sun(double jde, double eps) {
  final tau = (jde - 2451545) / 365250;
  final l = _limitDeg(_limitDeg(_series(_lTerms, tau) * _r2d) + 180) * _d2r;
  final b = -(_series(_bTerms, tau) * _r2d) * _d2r;
  final e = eps * _d2r;
  final alpha = _limitDeg(math.atan2(
          math.sin(l) * math.cos(e) - math.tan(b) * math.sin(e), math.cos(l)) *
      _r2d);
  final delta = math.asin(math.sin(b) * math.cos(e) +
          math.cos(b) * math.sin(e) * math.sin(l)) *
      _r2d;
  return (alpha, delta);
}

/// ميل دائرة البروج (Laskar) بالثواني القوسية.
double _obliquity(double jme) {
  final u = jme / 10;
  return 84381.448 +
      u * (-4680.93 + u * (-1.55 + u * (1999.25 + u * (-51.38 +
      u * (-249.67 + u * (-39.05 + u * (7.12 + u * (27.87 +
      u * (5.79 + u * 2.45)))))))));
}

double _gmst(double jd) {
  final jc = (jd - 2451545) / 36525;
  return _limitDeg(280.46061837 +
      360.98564736629 * (jd - 2451545) +
      jc * jc * (0.000387933 - jc / 38710000));
}

double _interpolate(List<double> v, double n) {
  double part(double d) => d.abs() >= 2 ? d - d.floorToDouble() : d;
  final a = part(v[1] - v[0]), b = part(v[2] - v[1]);
  return v[1] + n * (a + b + (b - a) * n) / 2;
}

double _altitudeHourAngle(double alt, double phi, double dec) {
  final c = (math.sin(alt * _d2r) -
          math.sin(phi * _d2r) * math.sin(dec * _d2r)) /
      (math.cos(phi * _d2r) * math.cos(dec * _d2r));
  return c < -1 || c > 1 ? double.nan : math.acos(c) * _r2d;
}

_Astro _dayAstro(DateTime date, double lon, double z) {
  final jdReq = _julianDay(
      date.year.toDouble(), date.month.toDouble(), date.day.toDouble(), z);
  final t = (jdReq - 2451545) / 36525;
  // خادم الموقع يحوّل التاريخ ذهاباً وإياباً، وقد يعيده الكسر العشري يوماً (نادر).
  final days = ((12 + (t * 36525 * 24 + z).floorToDouble()) / 24).floor();
  final used = DateTime.utc(2000, 1, 1 + days);
  final jd0 = _julianDay(
      used.year.toDouble(), used.month.toDouble(), used.day.toDouble(), z);
  final err = (((jd0 - 2451545) - (days - 0.5)) + z / 24) * 86400;
  final dT = 102.3 + t * (123.5 + t * 32.5);
  final eps =
      _obliquity((jdReq + dT / 86400 - 2451545) / 365250) / 3600 + _epsOff;
  final alpha = <double>[], delta = <double>[];
  for (var k = -1; k <= 1; k++) {
    final (ra, dec) = _sun(jd0 + k + dT / 86400, eps);
    alpha.add(ra);
    delta.add(dec);
  }
  final nu = _gmst(jd0) + _gmstOff;
  final a = _Astro(lon, dT, err, nu, alpha, delta);
  var m0 = (alpha[1] - lon - nu) / 360;
  if (m0 < 0) m0 += 1;
  a.m0 = m0;
  var transit = m0;
  for (var i = 0; i < 20; i++) {
    final step = -a.hourAngle(transit) / 360;
    transit += step;
    if (step.abs() < 0.0002) break;
  }
  if (transit < 0) transit += 1;
  a.transit = transit;
  return a;
}

/// الشروق أو الغروب بالتقريب المتتالي، أو null إن لم يستقر.
double? _newton(_Astro a, double phi, double start) {
  final sp = math.sin(phi * _d2r), cp = math.cos(phi * _d2r);
  var m = start;
  for (var i = 0; i < 20; i++) {
    final dec = _interpolate(a.delta, m + a.dT / 86400) * _d2r;
    final hh = a.hourAngle(m) * _d2r;
    final h =
        math.asin(sp * math.sin(dec) + cp * math.cos(dec) * math.cos(hh)) *
            _r2d;
    final dm = (h - _sunAlt) *
        math.cos(h * _d2r) /
        (360 * math.cos(dec) * cp * math.sin(hh));
    m += dm;
    if (dm.abs() < 0.0002) return m;
    if (dm.abs() > 5) return null;
  }
  return null;
}

// جداول مدار الأرض (VSOP87) كما في الأصل. لا تُعدَّل يدوياً.
// dart format off
const List<List<List<double>>> _lTerms = [[[1.75347, 0.0, 0.0], [0.033417, 4.669257, 6283.0758499914], [0.000349, 4.626102, 12566.1516999828], [3.497056e-05, 2.74411800971, 5753.3848848968], [3.417571e-05, 2.82886579606, 3.523118349], [3.135896e-05, 3.62767041758, 77713.7714681205], [2.676218e-05, 4.41808351397, 7860.4193924392], [2.342687e-05, 6.13516237631, 3930.2096962196], [1.324292e-05, 0.74246356352, 11506.7697697936], [1.273166e-05, 2.03709655772, 529.6909650946], [1.199167e-05, 1.10962944315, 1577.3435424478], [9.9025e-06, 5.23268129594, 5884.9268465832], [9.01855e-06, 2.04505443513, 26.2983197998], [8.57223e-06, 3.50849156957, 398.1490034082], [7.79786e-06, 1.17882652114, 5223.6939198022], [7.53141e-06, 2.53339053818, 5507.5532386674], [5.05264e-06, 4.58292563052, 18849.2275499742], [4.92379e-06, 4.20506639861, 775.522611324], [3.56655e-06, 2.91954116867, 0.0673103028], [3.17087e-06, 5.84901952218, 11790.6290886588], [2.84125e-06, 1.89869034186, 796.2980068164], [2.71039e-06, 0.31488607649, 10977.078804699], [2.4281e-06, 0.34481140906, 5486.777843175], [2.0616e-06, 4.80646606059, 2544.3144198834], [2.05385e-06, 1.86947813692, 5573.1428014331], [2.02261e-06, 2.45767795458, 6069.7767545534], [1.55516e-06, 0.83306073807, 213.299095438], [1.32212e-06, 3.41118275555, 2942.4634232916], [1.26184e-06, 1.0830263021, 20.7753954924], [1.15132e-06, 0.64544911683, 0.9803210682], [1.02851e-06, 0.63599846727, 4694.0029547076], [1.01895e-06, 0.97569221824, 15720.8387848784], [1.01724e-06, 4.26679821365, 7.1135470008], [9.9206e-07, 6.20992940258, 2146.1654164752], [9.7607e-07, 0.6810127227, 155.4203994342], [8.5803e-07, 5.98322631256, 161000.6857376741], [8.5128e-07, 1.29870743025, 6275.9623029906], [8.4711e-07, 3.67080093025, 71430.69561812909], [7.9637e-07, 1.807913307, 17260.1546546904], [7.8756e-07, 3.03698313141, 12036.4607348882], [7.4651e-07, 1.75508916159, 5088.6288397668], [7.3874e-07, 3.50319443167, 3154.6870848956], [7.3547e-07, 4.67926565481, 801.8209311238], [6.9627e-07, 0.83297596966, 9437.762934887], [6.2449e-07, 3.97763880587, 8827.3902698748], [6.1148e-07, 1.81839811024, 7084.8967811152], [5.6963e-07, 2.78430398043, 6286.5989683404], [5.6116e-07, 4.38694880779, 14143.4952424306], [5.5577e-07, 3.47006009062, 6279.5527316424], [5.1992e-07, 0.18914945834, 12139.5535091068], [5.1605e-07, 1.33282746983, 1748.016413067], [5.1145e-07, 0.28306864501, 5856.4776591154], [4.9e-07, 0.48735065033, 1194.4470102246], [4.1036e-07, 5.36817351402, 8429.2412664666], [4.0938e-07, 2.39850881707, 19651.048481098], [3.92e-07, 6.16832995016, 10447.3878396044], [3.677e-07, 6.04133859347, 10213.285546211], [3.6596e-07, 2.56955238628, 1059.3819301892], [3.5954e-07, 1.70876111898, 2352.8661537718], [3.5566e-07, 1.77597314691, 6812.766815086], [3.3291e-07, 0.59309499459, 17789.845619785], [3.0412e-07, 0.44294464135, 83996.84731811189], [3.0047e-07, 2.73975123935, 1349.8674096588], [2.5352e-07, 3.16470953405, 4690.4798363586]],
    [[6283.319667, 0.0, 0.0], [0.002061, 2.678235, 6283.0758499914], [4.30343e-05, 2.63512650414, 12566.1516999828], [4.25264e-06, 1.59046980729, 3.523118349], [1.19261e-06, 5.79557487799, 26.2983197998], [1.08977e-06, 2.96618001993, 1577.3435424478], [9.3478e-07, 2.59212835365, 18849.2275499742], [7.2122e-07, 1.13846158196, 529.6909650946], [6.7768e-07, 1.87472304791, 398.1490034082], [6.7327e-07, 4.40918235168, 5507.5532386674], [5.9027e-07, 2.8879703846, 5223.6939198022], [5.5976e-07, 2.17471680261, 155.4203994342], [4.5407e-07, 0.39803079805, 796.2980068164], [3.6369e-07, 0.46624739835, 775.522611324], [2.8958e-07, 2.64707383882, 7.1135470008], [2.0844e-07, 5.34138275149, 0.9803210682], [1.9097e-07, 1.84628332577, 5486.777843175], [1.8508e-07, 4.96855124577, 213.299095438], [1.7293e-07, 2.99116864949, 6275.9623029906], [1.6233e-07, 0.03216483047, 2544.3144198834], [1.5832e-07, 1.43049285325, 2146.1654164752], [1.4615e-07, 1.20532366323, 10977.078804699], [1.2461e-07, 2.83432285512, 1748.016413067], [1.1877e-07, 3.25804815607, 5088.6288397668], [1.1808e-07, 5.2737979048, 1194.4470102246], [1.1514e-07, 2.07502418155, 4694.0029547076], [1.0641e-07, 0.76614199202, 553.5694028424], [9.969e-08, 1.30262991097, 6286.5989683404], [9.721e-08, 4.23925472239, 1349.8674096588], [9.452e-08, 2.69957062864, 242.728603974], [8.577e-08, 5.64475868067, 951.7184062506], [7.576e-08, 5.30062664886, 2352.8661537718], [6.385e-08, 2.65033984967, 9437.762934887], [6.101e-08, 4.66632584188, 4690.4798363586]],
    [[0.000529, 0.0, 0.0], [8.719837e-05, 1.07209665242, 6283.0758499914], [3.09125e-06, 0.86728818832, 12566.1516999828], [2.7339e-07, 0.05297871691, 3.523118349], [1.6334e-07, 5.18826691036, 26.2983197998], [1.5752e-07, 3.6845788943, 155.4203994342], [9.541e-08, 0.75742297675, 18849.2275499742], [8.937e-08, 2.05705419118, 77713.7714681205], [6.952e-08, 0.8267330541, 775.522611324], [5.064e-08, 4.66284525271, 1577.3435424478], [4.061e-08, 1.03057162962, 7.1135470008], [3.81e-08, 3.4405080349, 5573.1428014331], [3.463e-08, 5.14074632811, 796.2980068164], [3.169e-08, 6.05291851171, 5507.5532386674], [3.02e-08, 1.19246506441, 242.728603974], [2.886e-08, 6.11652627155, 529.6909650946], [2.714e-08, 0.30637881025, 398.1490034082], [2.538e-08, 2.27992810679, 553.5694028424], [2.371e-08, 4.38118838167, 5223.6939198022], [2.079e-08, 3.75435330484, 0.9803210682]],
    [[2.89226e-06, 5.84384198723, 6283.0758499914], [3.4955e-07, 0.0, 0.0], [1.6819e-07, 5.48766912348, 12566.1516999828], [2.962e-08, 5.19577265202, 155.4203994342], [1.288e-08, 4.72200252235, 3.523118349], [7.14e-09, 5.30045809128, 18849.2275499742], [6.35e-09, 5.96925937141, 242.728603974]],
    [[1.14084e-06, 3.14159265359, 0.0], [7.717e-08, 4.13446589358, 6283.0758499914], [7.65e-09, 3.83803776214, 12566.1516999828]],
    [[8.78e-09, 3.14159265359, 0.0]]];
const List<List<List<double>>> _bTerms = [[[2.7962e-06, 3.19870156017, 84334.66158130829], [1.01643e-06, 5.42248619256, 5507.5532386674], [8.0445e-07, 3.88013204458, 5223.6939198022], [4.3806e-07, 3.70444689758, 2352.8661537718], [3.1933e-07, 4.00026369781, 1577.3435424478]],
    [[9.03e-08, 3.8972906189, 5507.5532386674], [6.177e-08, 1.73038850355, 5223.6939198022]]];
// dart format on
