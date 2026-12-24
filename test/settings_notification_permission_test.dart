import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_months.dart';
import 'package:solatify/features/settings/domain/entities/extra_reminder.dart';
import 'package:solatify/features/settings/domain/entities/settings_state.dart';
import 'package:solatify/features/settings/domain/repositories/settings_repository.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

void main() {
  test('saying yes to reminders in onboarding turns them on', () async {
    SettingsState fresh({required bool on}) => SettingsState(
      themeMode: ThemeMode.system,
      language: 'id',
      calculationMethod: 'Kemenag',
      onboardingCompleted: false,
      prayerOffsets: const {},
      adhanNotificationsEnabled: on,
    );

    final granted = _FakeSettingsRepository(fresh(on: false));
    final notifier = SettingsNotifier(granted);
    await notifier.applyOnboardingReminderAnswer(granted: true);
    expect(notifier.state.adhanNotificationsEnabled, isTrue);
    expect(granted.savedAdhanNotificationsEnabled, isTrue);

    final refused = _FakeSettingsRepository(fresh(on: true));
    final refusedNotifier = SettingsNotifier(refused);
    await refusedNotifier.applyOnboardingReminderAnswer(granted: false);
    expect(refusedNotifier.state.adhanNotificationsEnabled, isFalse);
    expect(refused.savedAdhanNotificationsEnabled, isFalse);
  });
}

class _FakeSettingsRepository implements SettingsRepository {
  _FakeSettingsRepository(this._settings);

  SettingsState _settings;
  bool? savedAdhanNotificationsEnabled;

  @override
  SettingsState getSettings() => _settings;

  @override
  Future<void> updateThemeMode(ThemeMode mode) async {
    _settings = _settings.copyWith(themeMode: mode);
  }

  @override
  Future<void> updateLanguage(String language) async {
    _settings = _settings.copyWith(language: language);
  }

  @override
  Future<void> updateCalculationMethod(String method) async {
    _settings = _settings.copyWith(calculationMethod: method);
  }

  @override
  Future<void> dismissMethodSuggestion() async {
    _settings = _settings.copyWith(methodSuggestionDismissed: true);
  }

  @override
  Future<void> updateRamadanLengths(Map<int, int> lengths) async {
    _settings = _settings.copyWith(ramadanLengths: lengths);
  }

  @override
  Future<void> updateHijriMonths(HijriMonths months) async {
    _settings = _settings.copyWith(hijriMonths: months);
  }

  @override
  Future<void> updateHijriDayAdjustment(int days) async {
    _settings = _settings.copyWith(hijriDayAdjustment: days);
  }

  @override
  Future<void> updateHighLatitudeRule(String rule) async {
    _settings = _settings.copyWith(highLatitudeRule: rule);
  }

  @override
  Future<void> updateAsrMadhab(String madhab) async {
    _settings = _settings.copyWith(asrMadhab: madhab);
  }

  @override
  Future<void> completeOnboarding() async {
    _settings = _settings.copyWith(onboardingCompleted: true);
  }

  @override
  Future<void> updatePrayerOffsets(Map<String, int> offsets) async {
    _settings = _settings.copyWith(prayerOffsets: offsets);
  }

  @override
  Future<void> updateAdhanNotificationsEnabled(bool enabled) async {
    savedAdhanNotificationsEnabled = enabled;
    _settings = _settings.copyWith(adhanNotificationsEnabled: enabled);
  }

  @override
  Future<void> updateEnabledPrayerNotifications(
    Map<String, bool> enabled,
  ) async {
    _settings = _settings.copyWith(enabledPrayerNotifications: enabled);
  }

  @override
  Future<void> updateSuhoorRings(bool rings) async {
    _settings = _settings.copyWith(suhoorRings: rings);
  }

  @override
  Future<void> updateSuhoorReminderMinutes(int minutes) async {}

  @override
  Future<void> updateExtraReminders(Set<ExtraReminder> reminders) async {
    _settings = _settings.copyWith(extraReminders: reminders);
  }

  @override
  Future<void> updateLastThirdReminderMinutes(int minutes) async {
    _settings = _settings.copyWith(lastThirdReminderMinutes: minutes);
  }

  @override
  Future<void> updatePrayerEndsReminderMinutes(int minutes) async {
    _settings = _settings.copyWith(prayerEndsReminderMinutes: minutes);
  }

  @override
  Future<void> updateKhatamReminderMinutes(int minutes) async {
    _settings = _settings.copyWith(khatamReminderMinutes: minutes);
  }

  @override
  Future<void> updatePreNotificationMinutes(int minutes) async {
    _settings = _settings.copyWith(preNotificationMinutes: minutes);
  }

  @override
  Future<void> updateNotificationSoundMode(String mode) async {
    _settings = _settings.copyWith(notificationSoundMode: mode);
  }

  @override
  Future<void> dismissIhtiyatNotice() async {
    _settings = _settings.copyWith(ihtiyatNoticeDismissed: true);
  }
}
