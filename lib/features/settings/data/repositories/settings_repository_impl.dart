import 'package:flutter/material.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_months.dart';
import 'package:solatify/features/settings/data/datasources/settings_local_data_source.dart';
import 'package:solatify/features/settings/domain/entities/extra_reminder.dart';
import 'package:solatify/features/settings/domain/entities/settings_state.dart';
import 'package:solatify/features/settings/domain/repositories/settings_repository.dart';

class SettingsRepositoryImpl implements SettingsRepository {
  const SettingsRepositoryImpl({required this.localDataSource});

  final SettingsLocalDataSource localDataSource;

  @override
  SettingsState getSettings() {
    return localDataSource.getSettings();
  }

  @override
  Future<void> updateThemeMode(ThemeMode mode) {
    return localDataSource.updateThemeMode(mode);
  }

  @override
  Future<void> updateLanguage(String language) {
    return localDataSource.updateLanguage(language);
  }

  @override
  Future<void> dismissMethodSuggestion() {
    return localDataSource.dismissMethodSuggestion();
  }

  @override
  Future<void> updateHijriMonths(HijriMonths months) {
    return localDataSource.updateHijriMonths(months);
  }

  @override
  Future<void> updateHijriDayAdjustment(int days) {
    return localDataSource.updateHijriDayAdjustment(days);
  }

  @override
  Future<void> updateRamadanLengths(Map<int, int> lengths) {
    return localDataSource.updateRamadanLengths(lengths);
  }

  @override
  Future<void> updateHighLatitudeRule(String rule) {
    return localDataSource.updateHighLatitudeRule(rule);
  }

  @override
  Future<void> updateAsrMadhab(String madhab) {
    return localDataSource.updateAsrMadhab(madhab);
  }

  @override
  Future<void> updateCalculationMethod(String method) {
    return localDataSource.updateCalculationMethod(method);
  }

  @override
  Future<void> completeOnboarding() {
    return localDataSource.completeOnboarding();
  }

  @override
  Future<void> updatePrayerOffsets(Map<String, int> offsets) {
    return localDataSource.updatePrayerOffsets(offsets);
  }

  @override
  Future<void> updateAdhanNotificationsEnabled(bool enabled) {
    return localDataSource.updateAdhanNotificationsEnabled(enabled);
  }

  @override
  Future<void> updateEnabledPrayerNotifications(Map<String, bool> enabled) {
    return localDataSource.updateEnabledPrayerNotifications(enabled);
  }

  @override
  Future<void> updatePreNotificationMinutes(int minutes) {
    return localDataSource.updatePreNotificationMinutes(minutes);
  }

  @override
  Future<void> updateSuhoorReminderMinutes(int minutes) {
    return localDataSource.updateSuhoorReminderMinutes(minutes);
  }

  @override
  Future<void> updateSuhoorRings(bool rings) {
    return localDataSource.updateSuhoorRings(rings);
  }

  @override
  Future<void> updateExtraReminders(Set<ExtraReminder> reminders) {
    return localDataSource.updateExtraReminders(reminders);
  }

  @override
  Future<void> updateKhatamReminderMinutes(int minutes) {
    return localDataSource.updateKhatamReminderMinutes(minutes);
  }

  @override
  Future<void> updateLastThirdReminderMinutes(int minutes) {
    return localDataSource.updateLastThirdReminderMinutes(minutes);
  }

  @override
  Future<void> updatePrayerEndsReminderMinutes(int minutes) {
    return localDataSource.updatePrayerEndsReminderMinutes(minutes);
  }

  @override
  Future<void> updateNotificationSoundMode(String mode) {
    return localDataSource.updateNotificationSoundMode(mode);
  }

  @override
  Future<void> dismissIhtiyatNotice() {
    return localDataSource.dismissIhtiyatNotice();
  }
}
