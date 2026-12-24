import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_timezone_service.dart';
import 'package:solatify/features/prayer_schedule/domain/services/asr_school_question.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

/// When Asr begins on a day under each school, where that is a question: in a
/// country with mosques of both, until the user has chosen. Null otherwise.
final asrQuestionProvider = Provider.autoDispose
    .family<Map<AsrMadhab, DateTime>?, DateTime>((ref, day) {
      final settings = ref.watch(settingsProvider);
      if (settings.asrMadhabChosen) return null;
      final location = ref.watch(locationProvider);
      if (!asksWhenAsrBegins(location.country)) return null;
      final timezoneName = PrayerTimezoneService.forLocation(location);
      DateTime asrUnder(AsrMadhab school) =>
          PrayerCalculationService.calculatePrayerTimes(
            latitude: location.latitude,
            longitude: location.longitude,
            date: PrayerCalculationService.noonOn(timezoneName, day),
            method: settings.calculationMethod,
            asrMadhab: school,
            highLatitudeRule: HighLatitudeRuleKey.fromKey(
              settings.highLatitudeRule,
            ),
            timezoneName: timezoneName,
            offsets: settings.prayerOffsets,
          )['ashar']!;
      return {for (final school in AsrMadhab.values) school: asrUnder(school)};
    });
