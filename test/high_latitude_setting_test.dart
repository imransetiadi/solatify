import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';
import 'package:solatify/features/settings/domain/entities/settings_state.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

SettingsState _state({String? rule}) => SettingsState(
  themeMode: ThemeMode.light,
  language: 'en',
  calculationMethod: 'MWL',
  onboardingCompleted: true,
  prayerOffsets: const {},
  adhanNotificationsEnabled: false,
  highLatitudeRule: rule ?? 'middle',
);

void main() {
  test('keys round-trip and unknown keys mean the middle of the night', () {
    for (final rule in HighLatitudeRule.values) {
      expect(HighLatitudeRuleKey.fromKey(rule.key), rule);
    }
    expect(
      HighLatitudeRuleKey.fromKey(null),
      HighLatitudeRule.middle_of_the_night,
    );
    expect(
      HighLatitudeRuleKey.fromKey('x'),
      HighLatitudeRule.middle_of_the_night,
    );
  });

  test('settings default to the middle of the night and copyWith keeps it', () {
    expect(_state().highLatitudeRule, 'middle');
    expect(
      _state().copyWith(highLatitudeRule: 'seventh').highLatitudeRule,
      'seventh',
    );
    expect(
      _state(rule: 'twilight').copyWith(language: 'id').highLatitudeRule,
      'twilight',
    );
  });

  test('the rule changes Isha at 60 N in midsummer, and is cached apart', () {
    tzdata.initializeTimeZones();
    DateTime isha(HighLatitudeRule rule) =>
        PrayerCalculationService.calculatePrayerTimes(
          latitude: 60.17,
          longitude: 24.94,
          date: DateTime.utc(2026, 6, 21, 10),
          method: 'MWL',
          timezoneName: 'Europe/Helsinki',
          highLatitudeRule: rule,
        )['isya']!;
    final middle = isha(HighLatitudeRule.middle_of_the_night);
    final seventh = isha(HighLatitudeRule.seventh_of_the_night);
    expect(middle, isNot(seventh));
    // A repeat call must not return the other rule's cached result.
    expect(isha(HighLatitudeRule.middle_of_the_night), middle);
    expect(isha(HighLatitudeRule.seventh_of_the_night), seventh);
  });
}
