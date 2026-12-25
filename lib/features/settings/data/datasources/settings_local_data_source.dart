import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/localization/first_run_language.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_months.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/prayer_offsets.dart';
import 'package:solatify/features/settings/domain/entities/extra_reminder.dart';
import 'package:solatify/features/settings/domain/entities/settings_state.dart';

abstract class SettingsLocalDataSource {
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
  Future<void> dismissIhtiyatNotice();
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
}

class SettingsLocalDataSourceImpl implements SettingsLocalDataSource {
  const SettingsLocalDataSourceImpl({this._phoneLocale = _platformLocale});

  final Locale Function() _phoneLocale;

  static Locale _platformLocale() => PlatformDispatcher.instance.locale;

  @override
  SettingsState getSettings() {
    try {
      // Nothing stored: the user never chose, so the app follows the phone.
      final themeStr = HiveService.getSetting('theme')?.toString();
      final method =
          (HiveService.getSetting(
                    'calculation_method',
                    defaultValue: 'Kemenag',
                  ) ??
                  'Kemenag')
              .toString();

      final storedMadhab = HiveService.getSetting('asr_madhab');
      final storedMonths = HiveService.getSetting(_hijriMonthsKey);
      final asrMadhab = storedMadhab == 'hanafi' ? 'hanafi' : 'standard';

      final storedRule = HiveService.getSetting('high_latitude_rule');
      final highLatitudeRule = HighLatitudeRuleKey.fromKey(
        storedRule?.toString(),
      ).key;

      final rawHijri = HiveService.getSetting('hijri_day_adjustment');
      final hijriDayAdjustment = rawHijri is int ? rawHijri.clamp(-2, 2) : 0;

      final methodSuggestionDismissed =
          HiveService.getSetting(_methodSuggestionKey) == true;

      final rawOnboarding = HiveService.getSetting(
        'onboarding_completed',
        defaultValue: false,
      );
      final onboarding = rawOnboarding is bool ? rawOnboarding : false;

      // Stored values may predate the limits or come from a backup.
      final offsets = sanitizePrayerOffsets(HiveService.getPrayerOffsets());
      final rawAdhanNotificationsEnabled = HiveService.getSetting(
        'adhan_notifications_enabled',
        defaultValue: false,
      );
      final adhanNotificationsEnabled = rawAdhanNotificationsEnabled is bool
          ? rawAdhanNotificationsEnabled
          : false;
      final enabledPrayerNotifications = _readEnabledPrayerNotifications();
      final preNotificationMinutes = _readPreNotificationMinutes();
      final notificationSoundMode = _readNotificationSoundMode();
      final ihtiyatNoticeDismissed =
          HiveService.getSetting(_ihtiyatNoticeKey, defaultValue: false) ==
          true;

      ThemeMode themeMode;
      switch (themeStr) {
        case 'light':
          themeMode = ThemeMode.light;
          break;
        case 'dark':
          themeMode = ThemeMode.dark;
          break;
        default:
          themeMode = ThemeMode.system;
      }

      return SettingsState(
        themeMode: themeMode,
        language: _readLanguage(onboardingCompleted: onboarding),
        calculationMethod: method,
        asrMadhab: asrMadhab,
        asrMadhabChosen: storedMadhab != null,
        highLatitudeRule: highLatitudeRule,
        highLatitudeRuleChosen: storedRule != null,
        hijriMonths: HijriMonths.fromKey(storedMonths),
        hijriMonthsChosen: storedMonths != null,
        hijriDayAdjustment: hijriDayAdjustment,
        ramadanLengths: _readRamadanLengths(),
        methodSuggestionDismissed: methodSuggestionDismissed,
        onboardingCompleted: onboarding,
        prayerOffsets: offsets,
        adhanNotificationsEnabled: adhanNotificationsEnabled,
        enabledPrayerNotifications: enabledPrayerNotifications,
        preNotificationMinutes: preNotificationMinutes,
        suhoorReminderMinutes: _readSuhoorReminderMinutes(),
        suhoorRings: HiveService.getSetting(_suhoorRingsKey) == true,
        extraReminders: ExtraReminder.fromStored(
          HiveService.getSetting(_extraRemindersKey),
        ),
        khatamReminderMinutes: _readKhatamReminderMinutes(),
        lastThirdReminderMinutes: _readLastThirdReminderMinutes(),
        prayerEndsReminderMinutes: _readPrayerEndsReminderMinutes(),
        notificationSoundMode: notificationSoundMode,
        ihtiyatNoticeDismissed: ihtiyatNoticeDismissed,
      );
    } catch (e) {
      return SettingsState(
        themeMode: ThemeMode.system,
        language: _phoneLanguage,
        calculationMethod: 'Kemenag',
        onboardingCompleted: false,
        prayerOffsets: {for (final key in prayerOffsetKeys) key: 0},
        adhanNotificationsEnabled: false,
      );
    }
  }

  String get _phoneLanguage => firstRunLanguage(_phoneLocale());

  /// The chosen language. Without one, a new user gets the language of the
  /// phone; anyone who finished onboarding before that existed has been
  /// using the app in Indonesian and stays there.
  String _readLanguage({required bool onboardingCompleted}) {
    final saved = HiveService.getSetting('language')?.toString();
    if (saved == null && !onboardingCompleted) return _phoneLanguage;
    return saved == 'en' ? 'en' : 'id';
  }

  Map<String, bool> _readEnabledPrayerNotifications() {
    final raw = HiveService.getSetting(
      'enabled_prayer_notifications',
      defaultValue: SettingsState.defaultEnabledPrayerNotifications,
    );
    if (raw is! Map) return SettingsState.defaultEnabledPrayerNotifications;

    return {
      for (final entry
          in SettingsState.defaultEnabledPrayerNotifications.entries)
        entry.key: raw[entry.key] is bool
            ? raw[entry.key] as bool
            : entry.value,
    };
  }

  int _readPreNotificationMinutes() {
    final raw = HiveService.getSetting(
      'pre_notification_minutes',
      defaultValue: SettingsState.defaultPreNotificationMinutes,
    );
    if (raw is int && const {0, 5, 10, 15}.contains(raw)) return raw;
    return SettingsState.defaultPreNotificationMinutes;
  }

  Map<int, int> _readRamadanLengths() {
    final raw = HiveService.getSetting(_ramadanLengthsKey);
    if (raw is! Map) return const {};
    return {
      for (final MapEntry(:key, :value) in raw.entries)
        if ((int.tryParse('$key'), value) case (final year?, 29 || 30))
          year: value as int,
    };
  }

  int _readSuhoorReminderMinutes() {
    final raw = HiveService.getSetting(_suhoorReminderKey);
    return SettingsState.suhoorReminderOptions.contains(raw) ? raw as int : 0;
  }

  int _readKhatamReminderMinutes() {
    final raw = HiveService.getSetting(_khatamReminderKey);
    return raw is int && raw >= 0 && raw < 24 * 60
        ? raw
        : SettingsState.defaultKhatamReminderMinutes;
  }

  int _readLastThirdReminderMinutes() {
    final raw = HiveService.getSetting(_lastThirdReminderKey);
    return SettingsState.lastThirdReminderOptions.contains(raw)
        ? raw as int
        : 0;
  }

  int _readPrayerEndsReminderMinutes() {
    final raw = HiveService.getSetting(_prayerEndsReminderKey);
    return SettingsState.prayerEndsReminderOptions.contains(raw)
        ? raw as int
        : SettingsState.defaultPrayerEndsReminderMinutes;
  }

  String _readNotificationSoundMode() {
    final raw = HiveService.getSetting(
      'notification_sound_mode',
      defaultValue: SettingsState.defaultNotificationSoundMode,
    )?.toString();
    if (const {'adhan', 'beep', 'silent'}.contains(raw)) return raw!;
    return SettingsState.defaultNotificationSoundMode;
  }

  @override
  Future<void> updateThemeMode(ThemeMode mode) async {
    String themeStr;
    switch (mode) {
      case ThemeMode.light:
        themeStr = 'light';
        break;
      case ThemeMode.dark:
        themeStr = 'dark';
        break;
      case ThemeMode.system:
        themeStr = 'system';
    }
    await HiveService.saveSetting('theme', themeStr);
  }

  @override
  Future<void> updateLanguage(String language) async {
    final normalizedLang = language == 'en' ? 'en' : 'id';
    await HiveService.saveSetting('language', normalizedLang);
  }

  @override
  Future<void> updateCalculationMethod(String method) async {
    await HiveService.saveSetting('calculation_method', method);
  }

  @override
  Future<void> updateHijriMonths(HijriMonths months) async {
    await HiveService.saveSetting(_hijriMonthsKey, months.key);
  }

  @override
  Future<void> updateHijriDayAdjustment(int days) async {
    await HiveService.saveSetting('hijri_day_adjustment', days.clamp(-2, 2));
  }

  @override
  Future<void> updateRamadanLengths(Map<int, int> lengths) async {
    await HiveService.saveSetting(_ramadanLengthsKey, {
      for (final MapEntry(:key, :value) in lengths.entries) '$key': value,
    });
  }

  @override
  Future<void> updateHighLatitudeRule(String rule) async {
    await HiveService.saveSetting(
      'high_latitude_rule',
      HighLatitudeRuleKey.fromKey(rule).key,
    );
  }

  @override
  Future<void> updateAsrMadhab(String madhab) async {
    await HiveService.saveSetting(
      'asr_madhab',
      madhab == 'hanafi' ? 'hanafi' : 'standard',
    );
  }

  @override
  Future<void> completeOnboarding() async {
    // Fixes the language the user just went through onboarding in, so it no
    // longer follows the phone.
    await updateLanguage(_readLanguage(onboardingCompleted: false));
    await HiveService.saveSetting('onboarding_completed', true);
  }

  static const _suhoorReminderKey = 'suhoor_reminder_minutes';
  static const _suhoorRingsKey = 'suhoor_rings';
  static const _hijriMonthsKey = 'hijri_months';
  static const _ramadanLengthsKey = 'ramadan_lengths';
  static const _extraRemindersKey = 'extra_reminders';
  static const _khatamReminderKey = 'khatam_reminder_minutes';
  static const _lastThirdReminderKey = 'last_third_reminder_minutes';
  static const _prayerEndsReminderKey = 'prayer_ends_reminder_minutes';
  static const _ihtiyatNoticeKey = 'ihtiyat_notice_dismissed';
  static const _methodSuggestionKey = 'method_suggestion_dismissed';

  @override
  Future<void> dismissMethodSuggestion() async {
    await HiveService.saveSetting(_methodSuggestionKey, true);
  }

  @override
  Future<void> dismissIhtiyatNotice() async {
    await HiveService.saveSetting(_ihtiyatNoticeKey, true);
  }

  @override
  Future<void> updatePrayerOffsets(Map<String, int> offsets) async {
    await HiveService.savePrayerOffsets(sanitizePrayerOffsets(offsets));
  }

  @override
  Future<void> updateAdhanNotificationsEnabled(bool enabled) async {
    await HiveService.saveSetting('adhan_notifications_enabled', enabled);
  }

  @override
  Future<void> updateEnabledPrayerNotifications(
    Map<String, bool> enabled,
  ) async {
    await HiveService.saveSetting('enabled_prayer_notifications', enabled);
  }

  @override
  Future<void> updatePreNotificationMinutes(int minutes) async {
    await HiveService.saveSetting('pre_notification_minutes', minutes);
  }

  @override
  Future<void> updateSuhoorReminderMinutes(int minutes) async {
    await HiveService.saveSetting(_suhoorReminderKey, minutes);
  }

  @override
  Future<void> updateSuhoorRings(bool rings) async {
    await HiveService.saveSetting(_suhoorRingsKey, rings);
  }

  @override
  Future<void> updateExtraReminders(Set<ExtraReminder> reminders) async {
    await HiveService.saveSetting(_extraRemindersKey, [
      for (final reminder in reminders) reminder.key,
    ]);
  }

  @override
  Future<void> updateKhatamReminderMinutes(int minutes) async {
    await HiveService.saveSetting(_khatamReminderKey, minutes);
  }

  @override
  Future<void> updateLastThirdReminderMinutes(int minutes) async {
    await HiveService.saveSetting(_lastThirdReminderKey, minutes);
  }

  @override
  Future<void> updatePrayerEndsReminderMinutes(int minutes) async {
    await HiveService.saveSetting(_prayerEndsReminderKey, minutes);
  }

  @override
  Future<void> updateNotificationSoundMode(String mode) async {
    await HiveService.saveSetting('notification_sound_mode', mode);
  }
}
