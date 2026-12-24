import 'package:adhan/adhan.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:solatify/core/utils/timezone_database.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/prayer_offsets.dart';
import 'package:solatify/features/prayer_schedule/domain/services/diyanet_timetable.dart';
import 'package:timezone/timezone.dart' as tz;

/// Simple in-memory cache for prayer calculations to avoid recalculating
class _PrayerCalcCache {
  static final Map<String, Map<String, DateTime>> _cache = {};

  static String _cacheKey(
    double lat,
    double lng,
    DateTime date,
    String method,
    String timezoneName,
    Map<String, int>? offsets,
  ) {
    final safe = offsets == null ? null : sanitizePrayerOffsets(offsets);
    final offsetStr = safe == null
        ? 'no_offset'
        : prayerOffsetKeys.map((key) => '$key=${safe[key]}').join(',');
    return '$lat:$lng:${date.year}-${date.month}-${date.day}:$method:$timezoneName:$offsetStr';
  }

  static Map<String, DateTime>? get(
    double lat,
    double lng,
    DateTime date,
    String method,
    String timezoneName,
    Map<String, int>? offsets,
  ) {
    return _cache[_cacheKey(lat, lng, date, method, timezoneName, offsets)];
  }

  static void set(
    double lat,
    double lng,
    DateTime date,
    String method,
    String timezoneName,
    Map<String, int>? offsets,
    Map<String, DateTime> times,
  ) {
    final key = _cacheKey(lat, lng, date, method, timezoneName, offsets);
    _cache[key] = times;
    // Room for the days that notifications and the widget look ahead, plus
    // the days browsed on the schedule page.
    if (_cache.length > 60) {
      _cache.remove(_cache.keys.first);
    }
  }
}

/// Conventions an official schedule applies on top of the astronomical
/// times. Kept apart from the user's own corrections: the standard decides
/// what "0 minutes" means, a correction only moves away from it.
class PrayerMethodStandard {
  const PrayerMethodStandard({
    this.ihtiyatMinutes = const {},
    this.roundUp = false,
    this.sunriseMinutes = 0,
  });

  /// Safety margin (ihtiyat) per prayer key, in minutes.
  final Map<String, int> ihtiyatMinutes;

  /// Round each time up to the next minute instead of to the nearest one,
  /// so a published minute is never earlier than the computed instant.
  final bool roundUp;

  /// Minutes added to sunrise (usually negative: a margin so the end of
  /// Fajr is never shown later than the official time).
  final int sunriseMinutes;

  static const none = PrayerMethodStandard();

  /// Kemenag RI: 2 minutes of ihtiyat, 3 for Dzuhur and Magrib, rounded up.
  ///
  /// Calibrated against Kemenag's published schedules (Bimas Islam, via
  /// api.myquran.com) for Banda Aceh, Medan, Jakarta, Surabaya, Denpasar,
  /// Makassar and Jayapura on four dates across the year: 86% of the times
  /// match to the minute and none is more than one minute off. Without it,
  /// every time was 2 to 4 minutes earlier than Kemenag's, which put the
  /// Magrib adhan before the official time to break the fast.
  static const kemenag = PrayerMethodStandard(
    ihtiyatMinutes: {
      'subuh': 2,
      'dzuhur': 3,
      'ashar': 2,
      'magrib': 3,
      'isya': 2,
    },
    roundUp: true,
    // Fitted like the margins above: with -3, 19 of 28 published Terbit
    // times match to the minute and all 28 are within one minute.
    sunriseMinutes: -3,
  );

  /// Algeria's Ministry of Religious Affairs: Maghrib three minutes after
  /// sunset, and every time rounded up.
  ///
  /// Compared with its calendar for 1448 AH (marw.gov.dz) for Algiers and
  /// Adrar on the first of each month: all within a minute. The calendar may
  /// not be reproduced, so the tests hold the rule and not its times.
  static const algeria = PrayerMethodStandard(
    ihtiyatMinutes: {'magrib': 3},
    roundUp: true,
  );

  /// Tunisia's National Institute of Meteorology (meteo.tn). Most of the
  /// margin is at Dhuhr, seven minutes after the sun is highest.
  static const tunisia = PrayerMethodStandard(
    ihtiyatMinutes: {'subuh': -1, 'dzuhur': 7, 'magrib': 3, 'isya': 1},
  );

  /// The Muftiyat of Kazakhstan (api.muftyat.kz): three minutes of margin
  /// south of 48 degrees north, five from there on.
  static const kazakhstanSouth = PrayerMethodStandard(
    ihtiyatMinutes: {'dzuhur': 3, 'ashar': 3, 'magrib': 3},
    sunriseMinutes: -3,
  );
  static const kazakhstanNorth = PrayerMethodStandard(
    ihtiyatMinutes: {'dzuhur': 5, 'ashar': 5, 'magrib': 5},
    sunriseMinutes: -5,
  );

  /// The Muftiyat of Kyrgyzstan (muftiyat.kg/kg/calendar/api): Maghrib seven
  /// minutes after the sunset it gives.
  static const kyrgyzstan = PrayerMethodStandard(
    ihtiyatMinutes: {'ashar': 1, 'magrib': 7},
  );

  /// The Muslim Board of Uzbekistan (muslim.uz).
  static const uzbekistan = PrayerMethodStandard(
    ihtiyatMinutes: {'dzuhur': 5, 'magrib': 4},
    sunriseMinutes: -5,
  );
}

/// Juristic school used for the start of Asr. Shafi'i, Maliki and Hanbali
/// use a shadow length of one times the object; Hanafi uses two times.
enum AsrMadhab {
  standard,
  hanafi;

  /// Parses a stored key; anything unknown falls back to [standard].
  static AsrMadhab fromKey(String? key) =>
      key == 'hanafi' ? AsrMadhab.hanafi : AsrMadhab.standard;
}

/// How Fajr and Isha are limited where twilight lasts all night. Stored as a
/// short key; [fromKey] falls back to the middle of the night.
extension HighLatitudeRuleKey on HighLatitudeRule {
  String get key => switch (this) {
    HighLatitudeRule.middle_of_the_night => 'middle',
    HighLatitudeRule.seventh_of_the_night => 'seventh',
    HighLatitudeRule.twilight_angle => 'twilight',
  };

  static HighLatitudeRule fromKey(String? key) => switch (key) {
    'seventh' => HighLatitudeRule.seventh_of_the_night,
    'twilight' => HighLatitudeRule.twilight_angle,
    _ => HighLatitudeRule.middle_of_the_night,
  };
}

/// Thrown for a day on which the sun does not rise or does not set at the
/// place, as in the summer and winter near the poles. The five times are
/// worked out from sunrise and sunset, so that day has none. Only the method
/// of Diyanet has a rule for it.
class SunDoesNotRiseOrSet implements Exception {
  const SunDoesNotRiseOrSet();
}

class PrayerCalculationService {
  static void _ensureTimezonesInitialized() =>
      TimezoneDatabase.ensureInitialized();

  /// adhan rounds every time to the nearest minute. Its times depend on the
  /// longitude only through the solar transit, at 4 minutes per degree, so
  /// computing 0.125 degrees further west yields each instant plus exactly
  /// 30 seconds, and nearest(t + 30 s) is t rounded up.
  static const double _roundUpLongitudeShift = 0.125;

  /// Minutes. In the course of the year solar noon is up to 16.5 minutes
  /// before or after its mean, plus the shift above.
  static const int _solarNoonSway = 18;

  /// What [methodName] adds to the astronomical times at [latitude].
  static PrayerMethodStandard standardFor(
    String methodName, {
    double latitude = 0,
  }) {
    switch (methodName) {
      case 'Kemenag':
        return PrayerMethodStandard.kemenag;
      case 'Algeria':
        return PrayerMethodStandard.algeria;
      case 'Tunisia':
        return PrayerMethodStandard.tunisia;
      case 'Kazakhstan':
        return latitude < 48
            ? PrayerMethodStandard.kazakhstanSouth
            : PrayerMethodStandard.kazakhstanNorth;
      case 'Kyrgyzstan':
        return PrayerMethodStandard.kyrgyzstan;
      case 'Uzbekistan':
        return PrayerMethodStandard.uzbekistan;
      default:
        // Unknown or legacy values fall back to Kemenag parameters in
        // [getParameters], so they get the Kemenag standard too.
        return _isKnownNonKemenag(methodName)
            ? PrayerMethodStandard.none
            : PrayerMethodStandard.kemenag;
    }
  }

  static bool _isKnownNonKemenag(String methodName) => const {
    'MWL',
    'MuslimWorldLeague',
    'Egypt',
    'Karachi',
    'Makkah',
    'UmmAlQura',
    'ISNA',
    'NorthAmerica',
    'Singapore',
    'JAKIM',
    'Dubai',
    'Turkey',
    'Qatar',
    'Kuwait',
    'MoonsightingCommittee',
    'Tehran',
  }.contains(methodName);

  /// Noon, [daysAhead] calendar days after the current day in
  /// [timezoneName], as an instant to pass to [calculatePrayerTimes].
  ///
  /// Stepping by `now.add(Duration(days: n))` lands on the wrong date around
  /// a DST change (a 23- or 25-hour day), and using the device's calendar
  /// is off when the selected city is in another timezone.
  static DateTime cityNoon(String timezoneName, DateTime now, int daysAhead) {
    final cityNow = cityTime(timezoneName, now);
    return noonOn(
      timezoneName,
      DateTime(cityNow.year, cityNow.month, cityNow.day + daysAhead),
    );
  }

  /// What the clocks in [timezoneName] show at the moment [now].
  static DateTime cityTime(String timezoneName, DateTime now) {
    _ensureTimezonesInitialized();
    return tz.TZDateTime.from(now, tz.getLocation(timezoneName));
  }

  /// Noon in [timezoneName] on the calendar day of [day], as an instant to
  /// pass to [calculatePrayerTimes]. Midnight on the phone is still the day
  /// before in a city further west.
  static DateTime noonOn(String timezoneName, DateTime day) {
    _ensureTimezonesInitialized();
    return tz.TZDateTime(
      tz.getLocation(timezoneName),
      day.year,
      day.month,
      day.day,
      12,
    );
  }

  /// Midnight at the start of the day [daysAhead] calendar days after the
  /// current day in [timezoneName].
  static DateTime cityDayStart(
    String timezoneName,
    DateTime now,
    int daysAhead,
  ) {
    final noon = cityNoon(timezoneName, now, daysAhead);
    return tz.TZDateTime(
      tz.getLocation(timezoneName),
      noon.year,
      noon.month,
      noon.day,
    );
  }

  /// Umm al-Qura sets Isha a fixed 90 minutes after Maghrib. The adhan
  /// library's documentation for this method says to add 30 minutes to it
  /// during Ramadan (the method's own convention, not a user correction).
  static const int ummAlQuraRamadanIshaExtraMinutes = 30;

  static bool _isUmmAlQuraKey(String methodName) =>
      methodName == 'Makkah' || methodName == 'UmmAlQura';

  /// True when [civilDate] (a date in the city) falls in Ramadan of the
  /// Umm al-Qura Hijri calendar.
  static bool isRamadan(DateTime civilDate) =>
      HijriCalendar.fromDate(civilDate).hMonth == 9;

  static CalculationParameters getParameters(String methodName) {
    // Settings stores the short keys ('MWL', 'ISNA', 'Makkah', 'Singapore');
    // the long names are kept as aliases for older stored values.
    switch (methodName) {
      case 'MWL':
      case 'MuslimWorldLeague':
        return CalculationMethod.muslim_world_league.getParameters();
      case 'Egypt':
        return CalculationMethod.egyptian.getParameters();
      case 'Karachi':
        return CalculationMethod.karachi.getParameters();
      case 'Makkah':
      case 'UmmAlQura':
        return CalculationMethod.umm_al_qura.getParameters();
      case 'ISNA':
      case 'NorthAmerica':
        return CalculationMethod.north_america.getParameters();
      case 'Singapore':
        return CalculationMethod.singapore.getParameters();
      case 'JAKIM':
        // Malaysia (JAKIM). Fajr at 18 degrees since the 116th National
        // Fatwa Committee (Nov 2019; was 20), Isha at 18. The +2 minutes
        // match JAKIM's published e-Solat times (11 zones, every day of 2026:
        // nearly all within 2 minutes, 3 on a few days in Perlis and Pahang).
        // Kelantan's Isha is computed differently and runs 4 to 6 minutes
        // earlier.
        final params = CalculationParameters(fajrAngle: 18.0, ishaAngle: 18.0)
          ..madhab = Madhab.shafi;
        params.methodAdjustments
          ..fajr = 2
          ..dhuhr = 2
          ..asr = 2
          ..maghrib = 2
          ..isha = 2;
        return params;
      case 'Dubai':
        return CalculationMethod.dubai.getParameters();
      case 'Turkey':
        return CalculationMethod.turkey.getParameters();
      case 'Qatar':
        return CalculationMethod.qatar.getParameters();
      case 'Kuwait':
        return CalculationMethod.kuwait.getParameters();
      case 'MoonsightingCommittee':
        return CalculationMethod.moon_sighting_committee.getParameters();
      case 'Tehran':
        return CalculationMethod.tehran.getParameters();
      // The next five follow their countries' published timetables, compared
      // in test/country_timetables_test.dart. Their minutes are in
      // [standardFor].
      case 'Algeria':
        return CalculationParameters(fajrAngle: 18.0, ishaAngle: 17.0)
          ..madhab = Madhab.shafi;
      case 'Tunisia':
        return CalculationParameters(fajrAngle: 18.0, ishaAngle: 18.0)
          ..madhab = Madhab.shafi;
      case 'Kazakhstan':
        // In the short nights of the north both prayers are a quarter of the
        // night away from sunset and sunrise: 15 of 60 degrees.
        return CalculationParameters(fajrAngle: 15.0, ishaAngle: 15.0)
          ..madhab = Madhab.hanafi
          ..highLatitudeRule = HighLatitudeRule.twilight_angle;
      case 'Kyrgyzstan':
        return CalculationParameters(fajrAngle: 18.0, ishaAngle: 16.0)
          ..madhab = Madhab.hanafi;
      case 'Uzbekistan':
        return CalculationParameters(fajrAngle: 15.5, ishaAngle: 15.0)
          ..madhab = Madhab.hanafi;
      case 'Kemenag':
      default:
        // Kemenag (Indonesian Ministry of Religious Affairs) standard
        // Fajr: 20 degrees, Isha: 18 degrees
        final params = CalculationParameters(fajrAngle: 20.0, ishaAngle: 18.0);
        params.madhab = Madhab.shafi;
        return params;
    }
  }

  /// What adhan gives for the calendar day of [cityDate], and how much later
  /// each of its times really is.
  ///
  /// adhan puts solar noon between 0:00 and 24:00 UTC of the day it is given.
  /// Near the date line that is not always the day in the city: in Samoa and
  /// Tonga it is the day after. In Fiji solar noon is around midnight UTC, and
  /// when it passes midnight adhan skips a day, with a Fajr at noon. So this
  /// asks for the day whose solar noon is closest to noon in the city. Where
  /// solar noon is within [_solarNoonSway] of midnight UTC, it asks for a
  /// place an hour (15 degrees) away.
  static (PrayerTimes, Duration) _adhanTimes(
    tz.TZDateTime cityDate,
    Coordinates place,
    CalculationParameters params,
  ) {
    final solarNoon = _meanSolarNoon(place.longitude);
    final hours = switch (solarNoon.inMinutes) {
      < _solarNoonSway => -1,
      > Duration.minutesPerDay - _solarNoonSway => 1,
      _ => 0,
    };
    final times = PrayerTimes(
      Coordinates(place.latitude, place.longitude + hours * 15),
      DateComponents.from(_solarDay(cityDate, place.longitude)),
      params,
    );
    return (times, Duration(hours: hours));
  }

  /// After midnight UTC.
  static Duration _meanSolarNoon(double longitude) =>
      Duration(minutes: (Duration.minutesPerDay / 2 - longitude * 4).round());

  /// The UTC day whose solar noon is closest to noon in the city.
  static DateTime _solarDay(tz.TZDateTime cityDate, double longitude) {
    final tz.TZDateTime(:year, :month, :day) = cityDate;
    final daysOff = tz.TZDateTime(
      cityDate.location,
      year,
      month,
      day,
      12,
    ).difference(DateTime.utc(year, month, day).add(_meanSolarNoon(longitude)));
    return DateTime.utc(
      year,
      month,
      day + (daysOff.inMinutes / Duration.minutesPerDay).round(),
    );
  }

  /// Whether [method] works out Fajr and Isha with a rule of its own at
  /// [latitude], in place of the high-latitude rule from the settings.
  static bool hasOwnHighLatitudeRule(String method, double latitude) =>
      method == 'Turkey' && DiyanetTimetable.covers(latitude);

  /// The key of the rule that counts at [latitude]: [chosen] from the settings,
  /// or 'diyanet'.
  static String highLatitudeRuleInUse({
    required String method,
    required double latitude,
    required String chosen,
  }) => hasOwnHighLatitudeRule(method, latitude) ? 'diyanet' : chosen;

  static DiyanetTimetable? _lastDiyanet;

  /// Diyanet's times on the calendar day of [cityDate], for a place where
  /// [hasOwnHighLatitudeRule] holds.
  static ({
    DateTime fajr,
    DateTime sunrise,
    DateTime dhuhr,
    DateTime asr,
    DateTime maghrib,
    DateTime isha,
  })
  _diyanetTimes(
    tz.TZDateTime cityDate,
    double latitude,
    double longitude, {
    bool hanafi = false,
  }) {
    final day = _solarDay(cityDate, longitude);
    // The rule needs the whole summer, and most callers ask for many days.
    var timetable = _lastDiyanet;
    if (timetable == null ||
        timetable.latitude != latitude ||
        timetable.longitude != longitude ||
        timetable.year != day.year) {
      timetable = _lastDiyanet = DiyanetTimetable(
        latitude: latitude,
        longitude: longitude,
        year: day.year,
      );
    }
    final times = timetable.on(day, asrShadow: hanafi ? 2 : 1);
    DateTime at(double minutes) => tz.TZDateTime.from(
      day.add(Duration(minutes: minutes.round())),
      cityDate.location,
    );
    return (
      fajr: at(times.fajr),
      sunrise: at(times.sunrise),
      dhuhr: at(times.dhuhr),
      asr: at(times.asr),
      maghrib: at(times.maghrib),
      isha: at(times.isha),
    );
  }

  /// How long [isha] comes after the next Fajr because of rounding, or zero.
  ///
  /// Where the twilight lasts all night, the middle-of-the-night rule puts both
  /// at the same moment. But adhan measures Isha with this night and Fajr with
  /// the one after it, a minute or two longer or shorter. A method that sets
  /// Isha at a fixed time after Maghrib keeps it, and it never moves before
  /// Maghrib.
  static Duration _ishaAfterNextFajr(
    tz.TZDateTime cityDate,
    Coordinates place,
    CalculationParameters params, {
    required DateTime isha,
    required DateTime maghrib,
  }) {
    if (place.latitude.abs() < _allNightTwilightLatitude ||
        params.ishaInterval > 0) {
      return Duration.zero;
    }
    try {
      final (next, later) = _adhanTimes(
        tz.TZDateTime(
          cityDate.location,
          cityDate.year,
          cityDate.month,
          cityDate.day + 1,
        ),
        place,
        params,
      );
      // The user's own corrections are meant as they are.
      final over = isha
          .subtract(Duration(minutes: params.adjustments.isha))
          .difference(
            next.fajr
                .add(later)
                .subtract(Duration(minutes: params.adjustments.fajr)),
          );
      return over > Duration.zero &&
              over <= _ishaRounding &&
              !isha.subtract(over).isBefore(maghrib)
          ? over
          : Duration.zero;
    } on ArgumentError {
      return Duration.zero; // No sunrise or sunset on the next day.
    }
  }

  /// Nearer to the equator no twilight of any method lasts all night: at 45
  /// degrees the sun still goes more than 21 degrees below the horizon.
  static const double _allNightTwilightLatitude = 45;
  static const Duration _ishaRounding = Duration(minutes: 5);

  /// Sunrise (Syuruq) for [date] in the city's timezone: the end of Fajr
  /// time. Informational only; it is not one of the five prayers and is kept
  /// out of [calculatePrayerTimes] so every consumer of that map is unchanged.
  static DateTime calculateSunrise({
    required double latitude,
    required double longitude,
    required DateTime date,
    required String method,
    required String timezoneName,
    HighLatitudeRule? highLatitudeRule,
  }) {
    _ensureTimezonesInitialized();
    final location = tz.getLocation(timezoneName);
    final targetDate = tz.TZDateTime.from(date, location);
    if (hasOwnHighLatitudeRule(method, latitude)) {
      return _diyanetTimes(targetDate, latitude, longitude).sunrise;
    }
    final standard = standardFor(method, latitude: latitude);
    final params = getParameters(method);
    params.methodAdjustments.sunrise += standard.sunriseMinutes;
    if (highLatitudeRule != null) params.highLatitudeRule = highLatitudeRule;
    final (prayerTimes, later) = _adhanTimes(
      targetDate,
      // Kemenag's sunrise is rounded to the nearest minute (unlike its
      // prayer times), so no longitude shift here.
      Coordinates(latitude, longitude),
      params,
    );
    return tz.TZDateTime.from(prayerTimes.sunrise.add(later), location);
  }

  static Map<String, DateTime> calculatePrayerTimes({
    required double latitude,
    required double longitude,
    required DateTime date,
    required String method,
    required String timezoneName,
    Map<String, int>? offsets, // In minutes, optional custom offset adjustments
    AsrMadhab? asrMadhab, // null keeps the method's own default
    HighLatitudeRule? highLatitudeRule, // null keeps adhan's default
  }) {
    _ensureTimezonesInitialized();
    final cacheMethod =
        '$method|${asrMadhab?.name ?? 'default'}|${highLatitudeRule?.name ?? 'default'}';

    // The civil date is the city's, not the device's: they differ around
    // midnight when the phone is in another timezone, and caching by the
    // device date returned the wrong day's times.
    final location = tz.getLocation(timezoneName);
    final targetDate = tz.TZDateTime.from(date, location);
    final cityDay = DateTime(targetDate.year, targetDate.month, targetDate.day);

    final cached = _PrayerCalcCache.get(
      latitude,
      longitude,
      cityDay,
      cacheMethod,
      timezoneName,
      offsets,
    );
    if (cached != null) {
      return cached;
    }
    if (hasOwnHighLatitudeRule(method, latitude)) {
      final times = _diyanetTimes(
        targetDate,
        latitude,
        longitude,
        hanafi: asrMadhab == AsrMadhab.hanafi,
      );
      final corrections = sanitizePrayerOffsets(offsets ?? const {});
      final result = {
        for (final (key, time) in [
          ('subuh', times.fajr),
          ('dzuhur', times.dhuhr),
          ('ashar', times.asr),
          ('magrib', times.maghrib),
          ('isya', times.isha),
        ])
          key: time.add(Duration(minutes: corrections[key]!)),
      };
      _PrayerCalcCache.set(
        latitude,
        longitude,
        cityDay,
        cacheMethod,
        timezoneName,
        offsets,
        result,
      );
      return result;
    }
    final standard = standardFor(method, latitude: latitude);
    final coordinates = Coordinates(
      latitude,
      standard.roundUp ? longitude - _roundUpLongitudeShift : longitude,
    );
    final params = getParameters(method);
    if (_isUmmAlQuraKey(method) && isRamadan(cityDay)) {
      params.ishaInterval += ummAlQuraRamadanIshaExtraMinutes;
    }
    if (method == 'Turkey') {
      params.ishaAngle = diyanetIshaAngle(
        latitude: latitude,
        timezoneName: timezoneName,
      );
    }
    if (asrMadhab != null) {
      params.madhab = asrMadhab == AsrMadhab.hanafi
          ? Madhab.hanafi
          : Madhab.shafi;
    }
    if (highLatitudeRule != null) {
      params.highLatitudeRule = highLatitudeRule;
    }

    // The method's own convention, then the user's correction on top.
    final ihtiyat = standard.ihtiyatMinutes;
    params.methodAdjustments.fajr += ihtiyat['subuh'] ?? 0;
    params.methodAdjustments.dhuhr += ihtiyat['dzuhur'] ?? 0;
    params.methodAdjustments.asr += ihtiyat['ashar'] ?? 0;
    params.methodAdjustments.maghrib += ihtiyat['magrib'] ?? 0;
    params.methodAdjustments.isha += ihtiyat['isya'] ?? 0;

    if (offsets != null) {
      final safe = sanitizePrayerOffsets(offsets);
      params.adjustments.fajr = safe['subuh']!;
      params.adjustments.dhuhr = safe['dzuhur']!;
      params.adjustments.asr = safe['ashar']!;
      params.adjustments.maghrib = safe['magrib']!;
      params.adjustments.isha = safe['isya']!;
    }

    final PrayerTimes prayerTimes;
    final Duration later;
    try {
      (prayerTimes, later) = _adhanTimes(targetDate, coordinates, params);
    } on ArgumentError {
      // adhan refuses a time that is not a number: the hour angle of a sunrise
      // or sunset that does not happen, on this day or the next.
      throw const SunDoesNotRiseOrSet();
    }

    // Beside the days without sunrise, the sun barely reaches the horizon and
    // adhan's Asr turns into nonsense, such as 01:26 in Tromsø on 23 November.
    final asr = prayerTimes.asr.subtract(
      Duration(minutes: params.adjustments.asr),
    );
    final hasAsr =
        asr.isAfter(
          prayerTimes.dhuhr.subtract(
            Duration(minutes: params.adjustments.dhuhr),
          ),
        ) &&
        asr.isBefore(
          prayerTimes.maghrib.subtract(
            Duration(minutes: params.adjustments.maghrib),
          ),
        );

    final ishaTooLate = _ishaAfterNextFajr(
      targetDate,
      coordinates,
      params,
      isha: prayerTimes.isha.add(later),
      maghrib: prayerTimes.maghrib.add(later),
    );

    // Convert UTC times from adhan to TZDateTime for the specific location
    DateTime inCity(DateTime time) =>
        tz.TZDateTime.from(time.add(later), location);
    final result = {
      'subuh': inCity(prayerTimes.fajr),
      'dzuhur': inCity(prayerTimes.dhuhr),
      if (hasAsr) 'ashar': inCity(prayerTimes.asr),
      'magrib': inCity(prayerTimes.maghrib),
      'isya': inCity(prayerTimes.isha.subtract(ishaTooLate)),
    };

    // Cache result for future calls
    _PrayerCalcCache.set(
      latitude,
      longitude,
      cityDay,
      cacheMethod,
      timezoneName,
      offsets,
      result,
    );

    return result;
  }
}
