import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/features/settings/domain/entities/extra_reminder.dart';
import 'package:solatify/features/settings/domain/entities/settings_state.dart';
import 'package:solatify/features/settings/domain/repositories/settings_repository.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

void main() {
  test(
    'syncAdhanNotificationsWithPermission turns setting off when denied',
    () async {
      final repository = _FakeSettingsRepository(
        const SettingsState(
          themeMode: ThemeMode.system,
          language: 'id',
          calculationMethod: 'Kemenag',
          onboardingCompleted: true,
          prayerOffsets: {
            'subuh': 0,
            'dzuhur': 0,
            'ashar': 0,
            'magrib': 0,
            'isya': 0,
          },
          adhanNotificationsEnabled: true,
        ),
      );
      final notifier = SettingsNotifier(repository);

      await notifier.syncAdhanNotificationsWithPermission(false);

      expect(notifier.state.adhanNotificationsEnabled, isFalse);
      expect(repository.savedAdhanNotificationsEnabled, isFalse);
    },
  );

  test(
    'syncAdhanNotificationsWithPermission keeps setting on when allowed',
    () async {
      final repository = _FakeSettingsRepository(
        const SettingsState(
          themeMode: ThemeMode.system,
          language: 'id',
          calculationMethod: 'Kemenag',
          onboardingCompleted: true,
          prayerOffsets: {
            'subuh': 0,
            'dzuhur': 0,
            'ashar': 0,
            'magrib': 0,
            'isya': 0,
          },
          adhanNotificationsEnabled: true,
        ),
      );
      final notifier = SettingsNotifier(repository);

      await notifier.syncAdhanNotificationsWithPermission(true);

      expect(notifier.state.adhanNotificationsEnabled, isTrue);
      expect(repository.savedAdhanNotificationsEnabled, isNull);
    },
  );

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
  Future<void> updateSuhoorReminderMinutes(int minutes) async {}

  @override
  Future<void> updateExtraReminders(Set<ExtraReminder> reminders) async {
    _settings = _settings.copyWith(extraReminders: reminders);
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
