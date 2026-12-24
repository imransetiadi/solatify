import 'package:adhan/adhan.dart' show HighLatitudeRule, Madhab;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/services/today_provider.dart';
import 'package:solatify/core/utils/calendar_days.dart';
import 'package:solatify/core/utils/location_service.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_timezone_service.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/location_entity.dart';
import 'package:solatify/features/prayer_schedule/domain/services/asr_school_question.dart';
import 'package:solatify/features/prayer_schedule/domain/services/high_latitude_night.dart';
import 'package:solatify/features/prayer_schedule/domain/services/method_suggestion.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

/// A city whose prayer times are shown beside those of the own one, for family
/// far away or a journey ahead. Null until one is chosen. The adhan, the
/// reminders and the widget know nothing of it.
class OtherCityNotifier extends StateNotifier<LocationEntity?> {
  OtherCityNotifier() : super(_read());

  static const _key = 'other_city';

  static LocationEntity? _read() {
    // From a backup it can be anything.
    if (HiveService.getSetting(_key) case {
      'latitude': final num latitude,
      'longitude': final num longitude,
      'city': final String city,
      'country': final String country,
      'timezone': final String? timezone,
    }) {
      return LocationEntity(
        latitude: latitude.toDouble(),
        longitude: longitude.toDouble(),
        city: city,
        country: country,
        timezoneName: timezone,
      );
    }
    return null;
  }

  /// Returns whether [city] is the other city from now on.
  Future<bool> choose(OfflineCity city) => show(
    LocationEntity(
      latitude: city.latitude,
      longitude: city.longitude,
      city: city.name,
      country: city.country,
      timezoneName: city.timezoneName,
    ),
  );

  Future<bool> remove() => show(null);

  Future<bool> show(LocationEntity? place) async {
    try {
      await HiveService.saveSetting(
        _key,
        place == null
            ? null
            : {
                'latitude': place.latitude,
                'longitude': place.longitude,
                'city': place.city,
                'country': place.country,
                'timezone': place.timezoneName,
              },
      );
    } catch (_) {
      return false;
    }
    if (mounted) state = place;
    return true;
  }
}

final otherCityProvider =
    StateNotifierProvider<OtherCityNotifier, LocationEntity?>(
      (ref) => OtherCityNotifier(),
    );

/// One day in the other city.
class OtherCityDay {
  const OtherCityDay({
    required this.now,
    required this.date,
    required this.times,
    required this.method,
    required this.isMethodOfCountry,
    required this.dependsOnRule,
    this.hanafiAsr,
    this.nextKey,
  });

  /// What the clock shows there.
  final DateTime now;
  final DateTime date;

  /// Empty where the sun does not rise or not set.
  final Map<String, DateTime> times;
  final String method;

  /// Whether [method] is the one commonly used there, and not only the own one.
  final bool isMethodOfCountry;

  /// Whether Fajr or Isha follow from a rule for short nights. Mosques there
  /// may use another one.
  final bool dependsOnRule;

  /// The Asr of the Hanafi school where it is common and [times] has the other
  /// one. Null elsewhere.
  final DateTime? hanafiAsr;

  /// The prayer of [times] that comes next. Null when that is one of another
  /// day.
  final String? nextKey;
}

/// The times of the other city on a day, or for null on the day it is there
/// now. The minutes of correction are for the own mosque and stay out of it.
final otherCityDayProvider = Provider.autoDispose
    .family<OtherCityDay?, DateTime?>((ref, chosenDay) {
      final place = ref.watch(otherCityProvider);
      if (place == null) return null;
      final settings = ref.watch(settingsProvider);
      final zone = PrayerTimezoneService.forLocation(place);
      final now = ref.watch(minuteProvider);
      final today = PrayerCalculationService.cityNoon(zone, now, 0);
      final date = chosenDay ?? today;
      final ofCountry = suggestCalculationMethod(place.country);
      final method = ofCountry ?? settings.calculationMethod;
      final own = HighLatitudeRuleKey.fromKey(settings.highLatitudeRule);
      // Who never needed the setting at home did not choose the default for a
      // city in the north.
      final rule = settings.highLatitudeRuleChosen
          ? own
          : recommendedHighLatitudeRule(place.latitude) ?? own;

      final school = AsrMadhab.fromKey(settings.asrMadhab);
      final isHanafiCommon =
          asksWhenAsrBegins(place.country) ||
          (suggestsOwnTimetable(place.country) &&
              PrayerCalculationService.getParameters(method).madhab ==
                  Madhab.hanafi);

      Map<String, DateTime> timesOn(
        DateTime day, {
        HighLatitudeRule? by,
        AsrMadhab? asr,
      }) {
        try {
          return PrayerCalculationService.calculatePrayerTimes(
            latitude: place.latitude,
            longitude: place.longitude,
            date: PrayerCalculationService.noonOn(zone, day),
            method: method,
            asrMadhab: asr ?? school,
            highLatitudeRule: by ?? rule,
            timezoneName: zone,
          );
        } on SunDoesNotRiseOrSet {
          return const {};
        }
      }

      /// Whether another rule than the least strict one moves a time, or that
      /// one itself has to, because the twilight lasts all night.
      bool ruleDecides(DateTime day) {
        const loosest = HighLatitudeRule.middle_of_the_night;
        final used = timesOn(day);
        final free = timesOn(day, by: loosest);
        if (used['subuh'] != free['subuh'] || used['isya'] != free['isya']) {
          return true;
        }
        final fajr = timesOn(addCalendarDays(day, 1), by: loosest)['subuh'];
        return switch (free['isya']) {
          final isha? when fajr != null => beginTogether((
            isha: isha,
            fajr: fajr,
          )),
          _ => false,
        };
      }

      final times = timesOn(date);
      String? next;
      if (calendarDaysBetween(today, date) == 0) {
        final lateIsha = timesOn(addCalendarDays(date, -1))['isya'];
        if (lateIsha == null || !lateIsha.isAfter(now)) {
          for (final MapEntry(:key, value: time) in times.entries) {
            if (time.isAfter(now) &&
                (next == null || time.isBefore(times[next]!))) {
              next = key;
            }
          }
        }
      }
      return OtherCityDay(
        now: PrayerCalculationService.cityTime(zone, now),
        date: date,
        times: times,
        method: method,
        isMethodOfCountry: ofCountry != null,
        dependsOnRule: ruleDecides(date),
        hanafiAsr: isHanafiCommon && school == AsrMadhab.standard
            ? timesOn(date, asr: AsrMadhab.hanafi)['ashar']
            : null,
        nextKey: next,
      );
    });
