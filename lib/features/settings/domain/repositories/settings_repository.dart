import 'package:flutter/material.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_months.dart';
import 'package:solatify/features/settings/domain/entities/extra_reminder.dart';
import 'package:solatify/features/settings/domain/entities/settings_state.dart';

abstract class SettingsRepository {
  SettingsState getSettings();
  Future<void> updateThemeMode(ThemeMode mode);
  Future<void> updateLanguage(String language);
  Future<void> updateCalculationMethod(String method);
  Future<void> updateAsrMadhab(String madhab);
  Future<void> updateHighLatitudeRule(String rule);
  Future<void> updateHijriMonths(HijriMonths months);
  Future<void> updateHijriDayAdjustment(int days);
  Future<void> updateRamadanLengths(Map<int, int> lengths);
  Future<void> dismissMethodSuggestion();
  Future<void> completeOnboarding();
  Future<void> updatePrayerOffsets(Map<String, int> offsets);
  Future<void> updateAdhanNotificationsEnabled(bool enabled);
  Future<void> updateEnabledPrayerNotifications(Map<String, bool> enabled);
  Future<void> updatePreNotificationMinutes(int minutes);
  Future<void> updateSuhoorReminderMinutes(int minutes);
  Future<void> updateSuhoorRings(bool rings);
  Future<void> updateExtraReminders(Set<ExtraReminder> reminders);
  Future<void> updateKhatamReminderMinutes(int minutes);
  Future<void> updateLastThirdReminderMinutes(int minutes);
  Future<void> updatePrayerEndsReminderMinutes(int minutes);
  Future<void> updateNotificationSoundMode(String mode);
  Future<void> dismissIhtiyatNotice();
}
