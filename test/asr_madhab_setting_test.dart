import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';
import 'package:solatify/features/settings/domain/entities/settings_state.dart';
import 'package:flutter/material.dart';

SettingsState _state({String? asr}) => SettingsState(
  themeMode: ThemeMode.light,
  language: 'en',
  calculationMethod: 'MWL',
  onboardingCompleted: true,
  prayerOffsets: const {},
  adhanNotificationsEnabled: false,
  asrMadhab: asr ?? 'standard',
);

void main() {
  test('AsrMadhab.fromKey maps stored keys and falls back to standard', () {
    expect(AsrMadhab.fromKey('hanafi'), AsrMadhab.hanafi);
    expect(AsrMadhab.fromKey('standard'), AsrMadhab.standard);
    expect(AsrMadhab.fromKey(null), AsrMadhab.standard);
    expect(AsrMadhab.fromKey('garbage'), AsrMadhab.standard);
  });

  test('SettingsState defaults to standard and copyWith keeps/changes it', () {
    expect(_state().asrMadhab, 'standard');
    expect(_state().copyWith(asrMadhab: 'hanafi').asrMadhab, 'hanafi');
    expect(_state(asr: 'hanafi').copyWith(language: 'id').asrMadhab, 'hanafi');
  });
}
