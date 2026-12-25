import 'package:flutter/material.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_correction.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_months.dart';
import 'package:solatify/features/settings/domain/entities/extra_reminder.dart';

class SettingsState {
  const SettingsState({
    required this.themeMode,
    required this.language,
    required this.calculationMethod,
    this.asrMadhab = 'standard',
    this.highLatitudeRule = 'middle',
    this.highLatitudeRuleChosen = false,
    this.hijriMonths = HijriMonths.ummAlQura,
    this.hijriMonthsChosen = false,
    this.asrMadhabChosen = false,
    this.hijriDayAdjustment = 0,
    this.ramadanLengths = const {},
    this.methodSuggestionDismissed = false,
    required this.onboardingCompleted,
    required this.prayerOffsets,
    required this.adhanNotificationsEnabled,
    this.enabledPrayerNotifications = defaultEnabledPrayerNotifications,
    this.preNotificationMinutes = defaultPreNotificationMinutes,
    this.suhoorReminderMinutes = 0,
    this.suhoorRings = false,
    this.extraReminders = const {},
    this.khatamReminderMinutes = defaultKhatamReminderMinutes,
    this.lastThirdReminderMinutes = 0,
    this.prayerEndsReminderMinutes = defaultPrayerEndsReminderMinutes,
    this.notificationSoundMode = defaultNotificationSoundMode,
    this.ihtiyatNoticeDismissed = false,
  });

  static const Map<String, bool> defaultEnabledPrayerNotifications = {
    'subuh': true,
    'dzuhur': true,
    'ashar': true,
    'magrib': true,
    'isya': true,
  };
  static const int defaultPreNotificationMinutes = 0;

  /// Choices for [suhoorReminderMinutes]; 0 is off.
  static const List<int> suhoorReminderOptions = [0, 30, 45, 60, 90];
  static const int defaultKhatamReminderMinutes = 20 * 60;

  /// Choices for [lastThirdReminderMinutes].
  static const List<int> lastThirdReminderOptions = [0, 60, 45, 30];

  /// Choices for [prayerEndsReminderMinutes].
  static const List<int> prayerEndsReminderOptions = [15, 30, 45, 60];
  static const int defaultPrayerEndsReminderMinutes = 30;
  static const String defaultNotificationSoundMode = 'adhan';

  final ThemeMode themeMode;
  final String language;
  final String calculationMethod;

  /// Asr shadow rule: 'standard' (one times, Shafi'i/Maliki/Hanbali) or
  /// 'hanafi' (two times).
  final String asrMadhab;

  /// The user picked [asrMadhab], also when it is the default one.
  final bool asrMadhabChosen;

  /// Fajr/Isha limit at high latitudes: 'middle', 'seventh' or 'twilight'.
  final String highLatitudeRule;

  /// The user picked [highLatitudeRule], also when it is the default one.
  final bool highLatitudeRuleChosen;

  /// The calendar that says when a Hijri month begins.
  final HijriMonths hijriMonths;

  /// The user picked [hijriMonths], also when it is the default one.
  final bool hijriMonthsChosen;

  /// Shift applied to Hijri event dates, -2 to 2 days.
  final int hijriDayAdjustment;

  /// How many days Ramadan had where the user lives, by Hijri year.
  final Map<int, int> ramadanLengths;

  /// The Hijri calendar with both corrections.
  HijriCorrection get hijri => HijriCorrection(
    months: hijriMonths,
    days: hijriDayAdjustment,
    ramadanLengths: ramadanLengths,
  );

  /// The one-time "use the method common in your country" card was
  /// answered, or the user chose a method themselves.
  final bool methodSuggestionDismissed;
  final bool onboardingCompleted;
  final Map<String, int> prayerOffsets;
  final bool adhanNotificationsEnabled;
  final Map<String, bool> enabledPrayerNotifications;
  final int preNotificationMinutes;

  /// Minutes before Fajr for the suhoor reminder on Ramadan days, or 0.
  final int suhoorReminderMinutes;

  /// Whether that reminder rings like an alarm clock, on Android.
  final bool suhoorRings;
  final Set<ExtraReminder> extraReminders;

  /// When [ExtraReminder.khatam] comes, in minutes after midnight.
  final int khatamReminderMinutes;

  /// When [ExtraReminder.lastThird] comes, in minutes before Fajr; 0 is the
  /// beginning of the last third of the night.
  final int lastThirdReminderMinutes;

  /// When [ExtraReminder.prayerEnds] comes, in minutes before the end.
  final int prayerEndsReminderMinutes;
  final String notificationSoundMode;

  /// The user has read that Kemenag times now include ihtiyat, which a
  /// manual correction may have been compensating for.
  final bool ihtiyatNoticeDismissed;

  SettingsState copyWith({
    ThemeMode? themeMode,
    String? language,
    String? calculationMethod,
    String? asrMadhab,
    String? highLatitudeRule,
    bool? highLatitudeRuleChosen,
    HijriMonths? hijriMonths,
    bool? hijriMonthsChosen,
    bool? asrMadhabChosen,
    int? hijriDayAdjustment,
    Map<int, int>? ramadanLengths,
    bool? methodSuggestionDismissed,
    bool? onboardingCompleted,
    Map<String, int>? prayerOffsets,
    bool? adhanNotificationsEnabled,
    Map<String, bool>? enabledPrayerNotifications,
    int? preNotificationMinutes,
    int? suhoorReminderMinutes,
    bool? suhoorRings,
    Set<ExtraReminder>? extraReminders,
    int? khatamReminderMinutes,
    int? lastThirdReminderMinutes,
    int? prayerEndsReminderMinutes,
    String? notificationSoundMode,
    bool? ihtiyatNoticeDismissed,
  }) {
    return SettingsState(
      themeMode: themeMode ?? this.themeMode,
      language: language ?? this.language,
      calculationMethod: calculationMethod ?? this.calculationMethod,
      asrMadhab: asrMadhab ?? this.asrMadhab,
      highLatitudeRule: highLatitudeRule ?? this.highLatitudeRule,
      highLatitudeRuleChosen:
          highLatitudeRuleChosen ?? this.highLatitudeRuleChosen,
      hijriMonths: hijriMonths ?? this.hijriMonths,
      hijriMonthsChosen: hijriMonthsChosen ?? this.hijriMonthsChosen,
      asrMadhabChosen: asrMadhabChosen ?? this.asrMadhabChosen,
      hijriDayAdjustment: hijriDayAdjustment ?? this.hijriDayAdjustment,
      ramadanLengths: ramadanLengths ?? this.ramadanLengths,
      methodSuggestionDismissed:
          methodSuggestionDismissed ?? this.methodSuggestionDismissed,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      prayerOffsets: prayerOffsets ?? this.prayerOffsets,
      adhanNotificationsEnabled:
          adhanNotificationsEnabled ?? this.adhanNotificationsEnabled,
      enabledPrayerNotifications:
          enabledPrayerNotifications ?? this.enabledPrayerNotifications,
      preNotificationMinutes:
          preNotificationMinutes ?? this.preNotificationMinutes,
      suhoorReminderMinutes:
          suhoorReminderMinutes ?? this.suhoorReminderMinutes,
      suhoorRings: suhoorRings ?? this.suhoorRings,
      extraReminders: extraReminders ?? this.extraReminders,
      khatamReminderMinutes:
          khatamReminderMinutes ?? this.khatamReminderMinutes,
      lastThirdReminderMinutes:
          lastThirdReminderMinutes ?? this.lastThirdReminderMinutes,
      prayerEndsReminderMinutes:
          prayerEndsReminderMinutes ?? this.prayerEndsReminderMinutes,
      notificationSoundMode:
          notificationSoundMode ?? this.notificationSoundMode,
      ihtiyatNoticeDismissed:
          ihtiyatNoticeDismissed ?? this.ihtiyatNoticeDismissed,
    );
  }
}
