import 'package:adhan/adhan.dart' show HighLatitudeRule;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/utils/calendar_days.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_timezone_service.dart';
import 'package:solatify/features/prayer_schedule/domain/services/high_latitude_night.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

/// What each high-latitude rule makes of the night after a day in the city,
/// when there is something to ask: Isha and Fajr begin together and the user
/// has not chosen a rule. Null otherwise.
final highLatitudeNightsProvider = Provider.autoDispose
    .family<Map<HighLatitudeRule, IshaAndFajr>?, DateTime>((ref, day) {
      final settings = ref.watch(settingsProvider);
      if (settings.highLatitudeRuleChosen) return null;
      final location = ref.watch(locationProvider);
      final timezoneName = PrayerTimezoneService.forLocation(location);
      DateTime timeOn(DateTime date, String key, HighLatitudeRule rule) =>
          PrayerCalculationService.calculatePrayerTimes(
            latitude: location.latitude,
            longitude: location.longitude,
            date: PrayerCalculationService.noonOn(timezoneName, date),
            method: settings.calculationMethod,
            asrMadhab: AsrMadhab.fromKey(settings.asrMadhab),
            highLatitudeRule: rule,
            timezoneName: timezoneName,
            offsets: settings.prayerOffsets,
          )[key]!;
      IshaAndFajr nightUnder(HighLatitudeRule rule) => (
        isha: timeOn(day, 'isya', rule),
        fajr: timeOn(addCalendarDays(day, 1), 'subuh', rule),
      );

      try {
        final current = HighLatitudeRuleKey.fromKey(settings.highLatitudeRule);
        if (!beginTogether(nightUnder(current))) return null;
        return {
          for (final rule in HighLatitudeRule.values) rule: nightUnder(rule),
        };
      } on SunDoesNotRiseOrSet {
        return null;
      }
    });
