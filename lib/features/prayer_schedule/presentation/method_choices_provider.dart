import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_timezone_service.dart';
import 'package:solatify/features/prayer_schedule/domain/services/method_suggestion.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

/// The Fajr and the Isha of one day.
typedef FajrAndIsha = ({DateTime fajr, DateTime isha});

/// The methods to choose from, with what each makes of the day, where the
/// mosques of the country follow different timetables. Null where there is
/// nothing to ask: another country, a question that was answered, or a method
/// of the list already in use.
final methodChoicesProvider = Provider.autoDispose
    .family<Map<String, FajrAndIsha>?, DateTime>((ref, day) {
      final settings = ref.watch(settingsProvider);
      if (settings.methodSuggestionDismissed) return null;
      final location = ref.watch(locationProvider);
      final methods = calculationMethodsToChooseFrom(location.country);
      if (methods.isEmpty || methods.contains(settings.calculationMethod)) {
        return null;
      }
      final timezoneName = PrayerTimezoneService.forLocation(location);
      FajrAndIsha timesWith(String method) {
        final times = PrayerCalculationService.calculatePrayerTimes(
          latitude: location.latitude,
          longitude: location.longitude,
          date: PrayerCalculationService.noonOn(timezoneName, day),
          method: method,
          asrMadhab: AsrMadhab.fromKey(settings.asrMadhab),
          highLatitudeRule: HighLatitudeRuleKey.fromKey(
            settings.highLatitudeRule,
          ),
          timezoneName: timezoneName,
          offsets: settings.prayerOffsets,
        );
        return (fajr: times['subuh']!, isha: times['isya']!);
      }

      try {
        return {for (final method in methods) method: timesWith(method)};
      } on SunDoesNotRiseOrSet {
        return null;
      }
    });
