import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_months.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/prayer_offsets.dart';
import 'package:solatify/features/settings/data/datasources/settings_local_data_source.dart';
import 'package:solatify/features/settings/data/repositories/settings_repository_impl.dart';
import 'package:solatify/features/settings/domain/entities/extra_reminder.dart';
import 'package:solatify/features/settings/domain/entities/settings_state.dart';
import 'package:solatify/features/settings/domain/repositories/settings_repository.dart';

// Data Source Provider
final settingsLocalDataSourceProvider = Provider<SettingsLocalDataSource>((
  ref,
) {
  return const SettingsLocalDataSourceImpl();
});

// Repository Provider
final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  final localDataSource = ref.watch(settingsLocalDataSourceProvider);
  return SettingsRepositoryImpl(localDataSource: localDataSource);
});

// Notifier
class SettingsNotifier extends StateNotifier<SettingsState> {
  SettingsNotifier(this._repository) : super(_repository.getSettings());

  final SettingsRepository _repository;

  Future<void> updateTheme(ThemeMode mode) async {
    await _repository.updateThemeMode(mode);
    state = state.copyWith(themeMode: mode);
  }

  Future<void> updateLanguage(String lang) async {
    final normalizedLang = lang == 'en' ? 'en' : 'id';
    await _repository.updateLanguage(normalizedLang);
    state = state.copyWith(language: normalizedLang);
  }

  Future<void> updateCalculationMethod(String method) async {
    await _repository.updateCalculationMethod(method);
    if (!mounted) return;
    state = state.copyWith(calculationMethod: method);
    // Choosing a method yourself answers the country suggestion too.
    await dismissMethodSuggestion();
  }

  Future<void> dismissMethodSuggestion() async {
    if (state.methodSuggestionDismissed) return;
    await _repository.dismissMethodSuggestion();
    if (!mounted) return;
    state = state.copyWith(methodSuggestionDismissed: true);
  }

  /// The adjustment made up for a difference to the calendar before, so with
  /// another one it starts again from nothing.
  Future<void> updateHijriMonths(HijriMonths months) async {
    final adjustment = months == state.hijriMonths
        ? state.hijriDayAdjustment
        : 0;
    await _repository.updateHijriDayAdjustment(adjustment);
    await _repository.updateHijriMonths(months);
    if (!mounted) return;
    state = state.copyWith(
      hijriMonths: months,
      hijriMonthsChosen: true,
      hijriDayAdjustment: adjustment,
    );
  }

  Future<void> updateHijriDayAdjustment(int days) async {
    final clamped = days.clamp(-2, 2);
    await _repository.updateHijriDayAdjustment(clamped);
    state = state.copyWith(hijriDayAdjustment: clamped);
  }

  /// Ramadan of [hijriYear] has [days] days, 29 or 30, where the user lives.
  /// Null takes the answer back.
  Future<void> setRamadanLength(int hijriYear, int? days) async {
    final lengths = {...state.ramadanLengths}..remove(hijriYear);
    if (days != null) lengths[hijriYear] = days;
    await _repository.updateRamadanLengths(lengths);
    if (!mounted) return;
    state = state.copyWith(ramadanLengths: lengths);
  }

  Future<void> updateHighLatitudeRule(String rule) async {
    final normalized = HighLatitudeRuleKey.fromKey(rule).key;
    await _repository.updateHighLatitudeRule(normalized);
    state = state.copyWith(
      highLatitudeRule: normalized,
      highLatitudeRuleChosen: true,
    );
  }

  Future<void> updateAsrMadhab(String madhab) async {
    final normalized = madhab == 'hanafi' ? 'hanafi' : 'standard';
    await _repository.updateAsrMadhab(normalized);
    state = state.copyWith(asrMadhab: normalized, asrMadhabChosen: true);
  }

  Future<void> completeOnboarding() async {
    await _repository.completeOnboarding();
    state = state.copyWith(onboardingCompleted: true);
  }

  /// Saves one prayer's correction. Throws when it cannot be stored, so the
  /// caller can tell the user; the state only changes once it is saved.
  Future<void> updatePrayerOffsets(String prayerKey, int minutes) async {
    if (!prayerOffsetKeys.contains(prayerKey)) {
      throw ArgumentError.value(prayerKey, 'prayerKey', 'Unknown prayer');
    }
    final newOffsets = sanitizePrayerOffsets({
      ...state.prayerOffsets,
      prayerKey: minutes,
    });
    await _repository.updatePrayerOffsets(newOffsets);
    state = state.copyWith(prayerOffsets: newOffsets);
  }

  Future<void> dismissIhtiyatNotice() async {
    await _repository.dismissIhtiyatNotice();
    state = state.copyWith(ihtiyatNoticeDismissed: true);
  }

  /// Sets every correction back to 0 (the method's standard time).
  Future<void> resetPrayerOffsets() async {
    final cleared = sanitizePrayerOffsets(const {});
    await _repository.updatePrayerOffsets(cleared);
    state = state.copyWith(prayerOffsets: cleared);
  }

  Future<void> updateAdhanNotificationsEnabled(bool enabled) async {
    await _repository.updateAdhanNotificationsEnabled(enabled);
    state = state.copyWith(adhanNotificationsEnabled: enabled);
  }

  Future<void> updateEnabledPrayerNotification(
    String prayerKey,
    bool enabled,
  ) async {
    final next = Map<String, bool>.from(state.enabledPrayerNotifications);
    next[prayerKey] = enabled;
    await _repository.updateEnabledPrayerNotifications(next);
    state = state.copyWith(enabledPrayerNotifications: next);
  }

  Future<void> updatePreNotificationMinutes(int minutes) async {
    final normalized = const {0, 5, 10, 15}.contains(minutes) ? minutes : 0;
    await _repository.updatePreNotificationMinutes(normalized);
    state = state.copyWith(preNotificationMinutes: normalized);
  }

  Future<void> updateSuhoorReminderMinutes(int minutes) async {
    final normalized = SettingsState.suhoorReminderOptions.contains(minutes)
        ? minutes
        : 0;
    await _repository.updateSuhoorReminderMinutes(normalized);
    state = state.copyWith(suhoorReminderMinutes: normalized);
  }

  Future<void> updateSuhoorRings(bool rings) async {
    await _repository.updateSuhoorRings(rings);
    state = state.copyWith(suhoorRings: rings);
  }

  Future<void> setExtraReminder(ExtraReminder reminder, bool enabled) async {
    final next = {...state.extraReminders};
    enabled ? next.add(reminder) : next.remove(reminder);
    // Shown first: a second switch tapped while this is being saved then
    // starts from the new choice.
    final previous = state.extraReminders;
    state = state.copyWith(extraReminders: next);
    try {
      await _repository.updateExtraReminders(next);
    } catch (_) {
      if (mounted) state = state.copyWith(extraReminders: previous);
      rethrow;
    }
  }

  Future<void> updateKhatamReminderMinutes(int minutes) async {
    await _repository.updateKhatamReminderMinutes(minutes);
    state = state.copyWith(khatamReminderMinutes: minutes);
  }

  Future<void> updateLastThirdReminderMinutes(int minutes) async {
    await _repository.updateLastThirdReminderMinutes(minutes);
    state = state.copyWith(lastThirdReminderMinutes: minutes);
  }

  Future<void> updatePrayerEndsReminderMinutes(int minutes) async {
    await _repository.updatePrayerEndsReminderMinutes(minutes);
    state = state.copyWith(prayerEndsReminderMinutes: minutes);
  }

  Future<void> updateNotificationSoundMode(String mode) async {
    final normalized = const {'adhan', 'beep', 'silent'}.contains(mode)
        ? mode
        : SettingsState.defaultNotificationSoundMode;
    await _repository.updateNotificationSoundMode(normalized);
    state = state.copyWith(notificationSoundMode: normalized);
  }

  /// Stores the answer to "Turn On Reminders" in onboarding. Reminders are
  /// off until the user asks for them; granting permission there is asking.
  Future<void> applyOnboardingReminderAnswer({required bool granted}) async {
    if (state.adhanNotificationsEnabled == granted) return;
    await updateAdhanNotificationsEnabled(granted);
  }
}

// Provider
final settingsProvider = StateNotifierProvider<SettingsNotifier, SettingsState>(
  (ref) {
    final repository = ref.watch(settingsRepositoryProvider);
    return SettingsNotifier(repository);
  },
);
