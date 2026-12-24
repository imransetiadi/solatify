import 'dart:math' as math;

/// The six times of a day, in minutes after midnight UTC of that day. Fajr can
/// be negative and Isha more than 24 hours, depending on the longitude.
typedef DiyanetTimes = ({
  double fajr,
  double sunrise,
  double dhuhr,
  double asr,
  double maghrib,
  double isha,
});

/// Diyanet's timetable for a year at a place in the north, with its own rule
/// for the short nights of summer.
///
/// Diyanet publishes the rule in "Tespit Kriterleri"
/// (https://awqatsalah.com/sub/34/tespit-kriterleri), from [northFrom] on:
/// - Fajr is at 18 degrees and Isha at 16 degrees, where those come.
/// - Where Fajr does not come, Isha is a share of the night after Maghrib and
///   Fajr is 18/16 of that share before sunrise. The share is a third of the
///   time from Maghrib to Fajr on the last day that still has a Fajr, against
///   the whole of that night. A place that has a Fajr all year takes the share
///   of 21 June, for that day only.
/// - Before and after, the times move evenly towards the estimated ones, from
///   the day on which the real one is 20 minutes away.
/// - Day and night are never shorter than 5 hours. That also gives a sunrise
///   and a sunset to the days that have none. Asr that does not come is at
///   Dhuhr.
/// - Sunrise is 7 minutes earlier for safety, Dhuhr 5, Asr 4 and Maghrib 7
///   later.
///
/// The text leaves open how long a night is and which sun it takes. Counted
/// from the Maghrib to the sunrise of the timetable, and with the sun as it
/// stands at midnight UTC, the outcome fits: see
/// test/diyanet_north_timetable_test.dart.
class DiyanetTimetable {
  DiyanetTimetable({
    required this.latitude,
    required this.longitude,
    required this.year,
  });

  final double latitude;
  final double longitude;
  final int year;

  /// The latitude from which Diyanet uses the rule. The text says 44.5, but
  /// the timetable of Genoa (44.41) has it too and that of Cernavodă (44.34)
  /// does not. In the south Diyanet does not use it: Dunedin, at 45.9 degrees,
  /// has the real times all year.
  static const double northFrom = 44.4;

  /// Beyond the last town of Svalbard. Further on, the Fajr of midwinter comes
  /// after the sunrise that the 5-hour day sets.
  static const double northTo = 80;

  static const double fajrAngle = 18;
  static const double ishaAngle = 16;

  static const double _horizon = 0.833;
  static const int _minutesPerDay = Duration.minutesPerDay;
  static const double _shortestDayOrNight = 5 * 60;
  static const double _nearEstimate = 20;

  late final DateTime _firstDay = DateTime.utc(year);
  late final int _solstice = _dayOfYear(DateTime.utc(year, 6, 21));
  late final int _lastDay = _dayOfYear(DateTime.utc(year, 12, 31));

  int _dayOfYear(DateTime utcDay) => utcDay.difference(_firstDay).inDays;

  static bool covers(double latitude) =>
      latitude >= northFrom && latitude <= northTo;

  /// The times of [day], a date in [year]. With [asrShadow] 2, Asr begins when
  /// the shadow has grown by twice the length of the object, as in the Hanafi
  /// school.
  DiyanetTimes on(DateTime day, {int asrShadow = 1}) {
    final n = _dayOfYear(DateTime.utc(day.year, day.month, day.day));
    return (
      fajr: _fajr(n),
      sunrise: _sunrise(n),
      dhuhr: _dhuhr(n),
      asr: _asr(n, asrShadow),
      maghrib: _maghrib(n),
      isha: _isha(n),
    );
  }

  // --- The sun ---------------------------------------------------------------

  final Map<int, ({double noon, double declination})> _suns = {};

  /// Solar noon in minutes after midnight UTC, and the declination in radians,
  /// of day [n] of the year. Low-precision formulas of Meeus, good to 0.01°.
  ({double noon, double declination}) _sun(int n) => _suns[n] ??= () {
    final days =
        _firstDay.millisecondsSinceEpoch / Duration.millisecondsPerDay +
        n -
        10957.5;
    final centuries = days / 36525;
    final meanLongitude = 280.46646 + 36000.76983 * centuries;
    final anomaly = _radians(357.52911 + 35999.05029 * centuries);
    final node = _radians(125.04 - 1934.136 * centuries);
    final longitudeOfSun = _radians(
      meanLongitude +
          (1.914602 - 0.004817 * centuries) * math.sin(anomaly) +
          0.019993 * math.sin(2 * anomaly) +
          0.000289 * math.sin(3 * anomaly) -
          0.00569 -
          0.00478 * math.sin(node),
    );
    final obliquity = _radians(
      23.439291 - 0.0130042 * centuries + 0.00256 * math.cos(node),
    );
    final rightAscension = _degrees(
      math.atan2(
        math.cos(obliquity) * math.sin(longitudeOfSun),
        math.cos(longitudeOfSun),
      ),
    );
    final siderealTime = 280.46061837 + 360.98564736629 * days;
    // Degrees by which the sun is ahead of the mean sun: under 5 in all.
    final ahead = (siderealTime - rightAscension) % 360 - 180;
    return (
      noon: _minutesPerDay / 2 - (longitude + ahead) * 4,
      declination: math.asin(math.sin(obliquity) * math.sin(longitudeOfSun)),
    );
  }();

  /// Minutes between solar noon and the moment the sun stands at [altitude]
  /// degrees. Null when it does not come down that far; zero when it does not
  /// come up that high.
  double? _fromNoon(int n, double altitude) {
    final declination = _sun(n).declination;
    final phi = _radians(latitude);
    final cosine =
        (math.sin(_radians(altitude)) - math.sin(phi) * math.sin(declination)) /
        (math.cos(phi) * math.cos(declination));
    if (cosine < -1) return null;
    return cosine > 1 ? 0 : _degrees(math.acos(cosine)) * 4;
  }

  // --- Day -------------------------------------------------------------------

  double _dhuhr(int n) => _sun(n).noon + 5;

  double _asr(int n, int shadow) {
    final distance = _radians(latitude) - _sun(n).declination;
    if (distance >= math.pi / 2) return _dhuhr(n); // No sun, no shadow.
    final altitude = math.atan(1 / (shadow + math.tan(distance)));
    final fromNoon = _fromNoon(n, _degrees(altitude)) ?? 0;
    return math.max(_sun(n).noon + fromNoon + 4, _dhuhr(n));
  }

  /// In summer the longest day has its Dhuhr in the middle. Before the
  /// solstice only Maghrib follows Dhuhr and sunrise stays where it will be on
  /// that day; after it, the other way round.
  double _sunrise(int n) {
    const half = (_minutesPerDay - _shortestDayOrNight) / 2;
    final earliest = _dhuhr(math.max(n, _solstice)) - half;
    final latest = _dhuhr(n) - _shortestDayOrNight / 2;
    final fromNoon = _fromNoon(n, -_horizon);
    return fromNoon == null
        ? earliest
        : (_sun(n).noon - fromNoon - 7).clamp(earliest, latest);
  }

  double _maghrib(int n) {
    const half = (_minutesPerDay - _shortestDayOrNight) / 2;
    final latest = _dhuhr(math.min(n, _solstice)) + half;
    final earliest = _dhuhr(n) + _shortestDayOrNight / 2;
    final fromNoon = _fromNoon(n, -_horizon);
    return fromNoon == null
        ? latest
        : (_sun(n).noon + fromNoon + 7).clamp(earliest, latest);
  }

  /// From the Maghrib of day [n] to the sunrise after it.
  double _night(int n) => _sunrise(n + 1) + _minutesPerDay - _maghrib(n);

  // --- Fajr and Isha ---------------------------------------------------------

  double? _realFajr(int n) {
    final fromNoon = _fromNoon(n, -fajrAngle);
    return fromNoon == null ? null : _sun(n).noon - fromNoon;
  }

  double? _realIsha(int n) {
    final fromNoon = _fromNoon(n, -ishaAngle);
    return fromNoon == null ? null : _sun(n).noon + fromNoon;
  }

  /// The first and the last day with estimated times: around 21 June, the days
  /// without a real Fajr and one more on either side.
  late final (int, int) _estimated = () {
    var (first, last) = (_solstice, _solstice);
    while (_realFajr(first) == null) {
      first--;
    }
    while (_realFajr(last) == null) {
      last++;
    }
    return (first, last);
  }();

  /// Isha comes this part of the night after Maghrib.
  late final double _share = () {
    final (day, _) = _estimated;
    final untilFajr = _realFajr(day)! + _minutesPerDay - _maghrib(day - 1);
    return untilFajr / 3 / _night(day - 1);
  }();

  /// Neither gets closer to the middle of the night than on 21 June.
  double _estimatedIsha(int n) {
    double on(int n) => _maghrib(n) + _share * _night(n);
    return n > _solstice ? math.min(on(n), on(_solstice)) : on(n);
  }

  double _estimatedFajr(int n) {
    double on(int n) =>
        _sunrise(n) - fajrAngle / ishaAngle * _share * _night(n - 1);
    return n < _solstice ? math.max(on(n), on(_solstice)) : on(n);
  }

  double _isha(int n) =>
      _between(n, _realIsha, _estimatedIsha, towardsNight: 1);

  double _fajr(int n) =>
      _between(n, _realFajr, _estimatedFajr, towardsNight: -1);

  /// The [real] time, the [estimated] one, or a step on the way from one to
  /// the other. Isha is later the deeper into the night it is, Fajr earlier:
  /// [towardsNight] is 1 or -1.
  double _between(
    int n,
    double? Function(int) real,
    double Function(int) estimated, {
    required int towardsNight,
  }) {
    final (first, last) = _estimated;
    bool beyond(double? time, double limit) =>
        time == null || (time - limit) * towardsNight >= 0;
    if (n >= first && n <= last) {
      final estimate = estimated(n);
      return beyond(real(n), estimate) ? estimate : real(n)!;
    }

    final edge = n < first ? first : last;
    final step = n < first ? -1 : 1;
    final target = estimated(edge);
    final limit = target - _nearEstimate * towardsNight;
    var start = edge;
    while (start + step >= 0 &&
        start + step <= _lastDay &&
        beyond(real(start + step), limit)) {
      start += step;
    }
    if ((n - start) * step > 0) return real(n)!;
    return limit + (target - limit) * (n - start) / (edge - start);
  }
}

/// Diyanet's angle for Isha at a place south of [DiyanetTimetable.northFrom]:
/// 16 degrees in countries that reach into the north, 17 elsewhere.
///
/// Read from Diyanet's own timetables for 2027 (namazvakitleri.diyanet.gov.tr)
/// in 60 cities. The time zone tells the countries apart; Serbia shares its
/// zone with Kosovo, which lies further south and has 17.
double diyanetIshaAngle({
  required double latitude,
  required String timezoneName,
}) {
  final north = timezoneName == 'Europe/Belgrade'
      ? latitude > 43.3
      : _ishaAt16.contains(timezoneName);
  return north || latitude >= DiyanetTimetable.northFrom
      ? DiyanetTimetable.ishaAngle
      : 17;
}

const Set<String> _ishaAt16 = {
  // France, Italy, Bosnia, Croatia, Romania
  'Europe/Paris', 'Europe/Monaco', 'Europe/Rome', 'Europe/Vatican',
  'Europe/San_Marino', 'Europe/Sarajevo', 'Europe/Zagreb', 'Europe/Bucharest',
  // Russia, Ukraine, Kazakhstan, China
  'Europe/Moscow', 'Asia/Vladivostok', 'Europe/Simferopol',
  'Asia/Almaty', 'Asia/Qyzylorda', 'Asia/Aqtau', 'Asia/Aqtobe',
  'Asia/Shanghai', 'Asia/Urumqi',
  // United States, Canada
  'America/New_York', 'America/Detroit', 'America/Chicago', 'America/Denver',
  'America/Boise', 'America/Phoenix', 'America/Los_Angeles',
  'America/Anchorage', 'Pacific/Honolulu', 'America/Toronto',
  'America/Halifax',
};

double _radians(double degrees) => degrees * math.pi / 180;
double _degrees(double radians) => radians * 180 / math.pi;
