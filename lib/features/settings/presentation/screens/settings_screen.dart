import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/navigation/app_routes.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/utils/clock_time.dart';
import 'package:solatify/core/widgets/glass_container.dart';
import 'package:solatify/core/widgets/islamic/islamic_decorations.dart';
import 'package:solatify/core/widgets/responsive_layout.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/features/notifications/data/services/notification_service.dart';
import 'package:solatify/features/notifications/presentation/providers/notification_scheduler_provider.dart';
import 'package:solatify/features/notifications/presentation/widgets/adhan_problem_notice.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_months.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/calculation_method_options.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_timezone_service.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/prayer_offsets.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/quran/presentation/khatam_provider.dart';
import 'package:solatify/features/settings/domain/entities/extra_reminder.dart';
import 'package:solatify/features/settings/domain/entities/settings_state.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';
import 'package:solatify/features/settings/presentation/widgets/arabic_text_size_sheet.dart';
import 'package:solatify/features/settings/presentation/widgets/backup_section.dart';
import 'package:solatify/features/settings/presentation/widgets/prayer_offset_dialog.dart';
import 'package:solatify/features/settings/presentation/widgets/settings_choice_sheet.dart';
import 'package:solatify/features/settings/presentation/widgets/settings_tiles.dart';
import 'package:solatify/features/settings/presentation/widgets/suhoor_ringing.dart';
import 'package:solatify/features/settings/presentation/widgets/update_tile.dart';
import 'package:solatify/features/settings/presentation/widgets/version_tile.dart';
import 'package:solatify/features/tracker/presentation/providers/excused_days_provider.dart';

export 'package:solatify/features/settings/presentation/widgets/prayer_offset_dialog.dart'
    show normalizePrayerOffsetInput, prayerOffsetInputFormatter;

enum PrayerOffsetType { subuh, dzuhur, ashar, magrib, isya }

/// The fasts next to each other.
const List<ExtraReminder> _extraReminders = [
  ExtraReminder.morningDhikr,
  ExtraReminder.eveningDhikr,
  ExtraReminder.kahf,
  ExtraReminder.voluntaryFast,
  ExtraReminder.whiteDaysFast,
  ExtraReminder.yearlyFasts,
  ExtraReminder.khatam,
  ExtraReminder.lastThird,
  ExtraReminder.prayerEnds,
];

class _NotificationV2Controls extends StatelessWidget {
  const _NotificationV2Controls({
    required this.settings,
    required this.onPrayerChanged,
    required this.onReminderChanged,
    required this.onSuhoorReminderChanged,
    required this.onSuhoorRingsChanged,
    required this.onSoundModeChanged,
  });

  final SettingsState settings;
  final Future<void> Function(String prayerKey, bool enabled) onPrayerChanged;
  final Future<void> Function(int minutes) onReminderChanged;
  final Future<void> Function(int minutes) onSuhoorReminderChanged;
  final Future<void> Function(bool rings) onSuhoorRingsChanged;
  final Future<void> Function(String mode) onSoundModeChanged;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    const prayerKeys = ['subuh', 'dzuhur', 'ashar', 'magrib', 'isya'];
    final soundModes = {
      'adhan': l.adhanSoundMode,
      'beep': l.beepSoundMode,
      'silent': l.silentSoundMode,
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        SolatifySpacing.sm,
        SolatifySpacing.sm,
        SolatifySpacing.sm,
        SolatifySpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SettingsSubheading(title: l.notificationPerPrayerTitle),
          const SizedBox(height: SolatifySpacing.xs),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: prayerKeys.map((prayerKey) {
              final selected =
                  settings.enabledPrayerNotifications[prayerKey] != false;
              return FilterChip(
                label: Text(l.prayerName(prayerKey)),
                selected: selected,
                onSelected: (value) {
                  SolatifyHaptics.light();
                  onPrayerChanged(prayerKey, value);
                },
              );
            }).toList(),
          ),
          const SizedBox(height: SolatifySpacing.md),
          SettingsSubheading(title: l.preNotificationReminder),
          const SizedBox(height: SolatifySpacing.xs),
          _MinutesChips(
            options: const [0, 5, 10, 15],
            selected: settings.preNotificationMinutes,
            onChanged: onReminderChanged,
          ),
          const SizedBox(height: SolatifySpacing.md),
          SettingsSubheading(title: l.suhoorReminder),
          const SizedBox(height: SolatifySpacing.xs),
          _MinutesChips(
            options: SettingsState.suhoorReminderOptions,
            selected: settings.suhoorReminderMinutes,
            onChanged: onSuhoorReminderChanged,
          ),
          if (settings.suhoorReminderMinutes > 0 && NotificationService.canRing)
            SuhoorRinging(
              rings: settings.suhoorRings,
              onChanged: onSuhoorRingsChanged,
            ),
          const SizedBox(height: SolatifySpacing.md),
          SettingsSubheading(title: l.notificationSoundMode),
          const SizedBox(height: SolatifySpacing.xs),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: soundModes.entries.map((entry) {
              return ChoiceChip(
                label: Text(entry.value),
                selected: settings.notificationSoundMode == entry.key,
                onSelected: (_) {
                  SolatifyHaptics.selection();
                  onSoundModeChanged(entry.key);
                },
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

/// How many minutes before a prayer to remind, with 0 shown as "off".
class _MinutesChips extends StatelessWidget {
  const _MinutesChips({
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final List<int> options;
  final int selected;
  final Future<void> Function(int minutes) onChanged;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final minutes in options)
          ChoiceChip(
            label: Text(minutes == 0 ? l.noReminder : '$minutes ${l.minutes}'),
            selected: selected == minutes,
            onSelected: (_) {
              SolatifyHaptics.selection();
              onChanged(minutes);
            },
          ),
      ],
    );
  }
}

extension PrayerOffsetTypeExtension on PrayerOffsetType {
  String get nameId {
    switch (this) {
      case PrayerOffsetType.subuh:
        return 'Subuh';
      case PrayerOffsetType.dzuhur:
        return 'Dzuhur';
      case PrayerOffsetType.ashar:
        return 'Ashar';
      case PrayerOffsetType.magrib:
        return 'Magrib';
      case PrayerOffsetType.isya:
        return 'Isya';
    }
  }

  String get key {
    switch (this) {
      case PrayerOffsetType.subuh:
        return 'subuh';
      case PrayerOffsetType.dzuhur:
        return 'dzuhur';
      case PrayerOffsetType.ashar:
        return 'ashar';
      case PrayerOffsetType.magrib:
        return 'magrib';
      case PrayerOffsetType.isya:
        return 'isya';
    }
  }

  IconData get icon {
    switch (this) {
      case PrayerOffsetType.subuh:
        return Icons.wb_twilight_rounded;
      case PrayerOffsetType.dzuhur:
        return Icons.wb_sunny_outlined;
      case PrayerOffsetType.ashar:
        return Icons.filter_drama_outlined;
      case PrayerOffsetType.magrib:
        return Icons.nights_stay_outlined;
      case PrayerOffsetType.isya:
        return Icons.bedtime_outlined;
    }
  }
}

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  /// Today's times for the saved location and method, without any manual
  /// correction, so the dialog can preview and validate a new value.
  /// Null when they cannot be calculated; the dialog then edits blind.
  Map<String, DateTime>? _standardTimesToday(SettingsState settings) {
    try {
      final location = ref.read(locationProvider);
      return PrayerCalculationService.calculatePrayerTimes(
        latitude: location.latitude,
        longitude: location.longitude,
        date: DateTime.now(),
        method: settings.calculationMethod,
        asrMadhab: AsrMadhab.fromKey(settings.asrMadhab),
        highLatitudeRule: HighLatitudeRuleKey.fromKey(
          settings.highLatitudeRule,
        ),
        timezoneName: PrayerTimezoneService.forLocation(location),
        offsets: const {},
      );
    } catch (e) {
      debugPrint('Could not calculate standard prayer times: $e');
      return null;
    }
  }

  Future<void> _showPrayerOffsetDialog(
    PrayerOffsetType prayer,
    int currentOffset,
  ) async {
    final l = AppLocalizations.of(context);
    final settings = ref.read(settingsProvider);
    SolatifyHaptics.selection();
    final offset = await showPrayerOffsetDialog(
      context: context,
      title: l.setPrayerOffset(l.prayerName(prayer.key)),
      prayerKey: prayer.key,
      initialOffset: currentOffset,
      standardTimes: _standardTimesToday(settings),
      offsets: settings.prayerOffsets,
    );
    if (offset == null || offset == currentOffset || !mounted) return;
    try {
      await ref
          .read(settingsProvider.notifier)
          .updatePrayerOffsets(prayer.key, offset);
    } catch (e) {
      debugPrint('Error saving prayer offset: $e');
    }
  }

  Future<void> _resetPrayerOffsets() async {
    final l = AppLocalizations.of(context);
    final title = l.isEnglish
        ? 'Reset all corrections?'
        : 'Kembalikan semua koreksi?';
    SolatifyHaptics.selection();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        semanticLabel: title,
        title: Text(title),
        content: Text(
          l.isEnglish
              ? 'Every prayer goes back to the standard time of the selected '
                    'calculation method.'
              : 'Semua waktu salat kembali ke waktu standar metode '
                    'perhitungan yang dipilih.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l.isEnglish ? 'Reset' : 'Kembalikan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(settingsProvider.notifier).resetPrayerOffsets();
    } catch (e) {
      debugPrint('Error resetting prayer offsets: $e');
    }
  }

  Future<void> _showCalculationMethodSheet(String currentMethod) async {
    final l = AppLocalizations.of(context);
    SolatifyHaptics.selection();
    final method = await showSettingsChoiceSheet<String>(
      context: context,
      title: l.calculationMethod,
      selected: currentMethod,
      choices: [
        for (final entry in calculationMethodLabels.entries)
          SettingsChoice(value: entry.key, label: entry.value),
      ],
    );
    if (method == null || method == currentMethod || !mounted) return;
    ref.read(settingsProvider.notifier).updateCalculationMethod(method);
  }

  Future<void> _showHighLatitudeSheet(String current) async {
    final l = AppLocalizations.of(context);
    SolatifyHaptics.selection();
    if (current == 'diyanet') {
      await showSettingsChoiceSheet<String>(
        context: context,
        title: l.highLatitudeRule,
        description: l.diyanetRuleNote,
        selected: current,
        choices: [
          SettingsChoice(
            value: current,
            label: l.highLatitudeRuleLabel(current),
            description: l.diyanetRuleDescription,
          ),
        ],
      );
      return;
    }
    final rule = await showSettingsChoiceSheet<String>(
      context: context,
      title: l.highLatitudeRule,
      description: l.highLatitudeRuleNote,
      selected: current,
      choices: [
        for (final key in const ['middle', 'seventh', 'twilight'])
          SettingsChoice(
            value: key,
            label: l.highLatitudeRuleLabel(key),
            description: l.highLatitudeRuleDescription(key),
          ),
      ],
    );
    if (rule == null || rule == current || !mounted) return;
    ref.read(settingsProvider.notifier).updateHighLatitudeRule(rule);
  }

  Future<void> _showHijriMonthsSheet(SettingsState settings) async {
    final l = AppLocalizations.of(context);
    SolatifyHaptics.selection();
    final months = await showSettingsChoiceSheet<HijriMonths>(
      context: context,
      title: l.hijriMonths,
      description: l.hijriMonthsNote(settings.hijriDayAdjustment),
      selected: settings.hijriMonths,
      choices: [
        for (final months in HijriMonths.values)
          SettingsChoice(
            value: months,
            label: l.hijriMonthsLabel(months),
            description: l.hijriMonthsDescription(months),
          ),
      ],
    );
    if (months == null || months == settings.hijriMonths || !mounted) return;
    ref.read(settingsProvider.notifier).updateHijriMonths(months);
  }

  Future<void> _showHijriAdjustmentSheet(int current) async {
    final l = AppLocalizations.of(context);
    SolatifyHaptics.selection();
    final days = await showSettingsChoiceSheet<int>(
      context: context,
      title: l.hijriAdjustment,
      description: l.hijriAdjustmentNote(
        ref.read(settingsProvider).hijriMonths,
      ),
      selected: current,
      choices: [
        for (final d in const [-2, -1, 0, 1, 2])
          SettingsChoice(value: d, label: l.hijriAdjustmentLabel(d)),
      ],
    );
    if (days == null || days == current || !mounted) return;
    ref.read(settingsProvider.notifier).updateHijriDayAdjustment(days);
  }

  Future<void> _showAsrMadhabSheet(String current) async {
    final l = AppLocalizations.of(context);
    SolatifyHaptics.selection();
    final madhab = await showSettingsChoiceSheet<String>(
      context: context,
      title: l.asrMadhab,
      selected: current,
      choices: [
        SettingsChoice(value: 'standard', label: l.asrMadhabStandard),
        SettingsChoice(value: 'hanafi', label: l.asrMadhabHanafi),
      ],
    );
    if (madhab == null || madhab == current || !mounted) return;
    ref.read(settingsProvider.notifier).updateAsrMadhab(madhab);
  }

  Future<void> _showLanguageSheet(String currentLang) async {
    final l = AppLocalizations.of(context);
    SolatifyHaptics.selection();
    final lang = await showSettingsChoiceSheet<String>(
      context: context,
      title: l.chooseLanguage,
      selected: currentLang,
      choices: [
        SettingsChoice(value: 'id', label: l.indonesiaLanguage),
        SettingsChoice(value: 'en', label: l.englishLanguage),
      ],
    );
    if (lang == null || lang == currentLang || !mounted) return;
    ref.read(settingsProvider.notifier).updateLanguage(lang);
  }

  Future<void> _chooseKhatamReminderTime(int current) async {
    SolatifyHaptics.selection();
    final chosen = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
      helpText: AppLocalizations.of(context).khatamReminderTime,
    );
    if (chosen == null) return;
    // The scheduler follows this on its own.
    await ref
        .read(settingsProvider.notifier)
        .updateKhatamReminderMinutes(chosen.hour * 60 + chosen.minute);
  }

  Future<void> _showLastThirdReminderSheet(int current) async {
    final l = AppLocalizations.of(context);
    SolatifyHaptics.selection();
    final minutes = await showSettingsChoiceSheet<int>(
      context: context,
      title: l.lastThirdReminderTime,
      selected: current,
      choices: [
        for (final minutes in SettingsState.lastThirdReminderOptions)
          SettingsChoice(value: minutes, label: l.lastThirdReminderAt(minutes)),
      ],
    );
    if (minutes == null) return;
    // The scheduler follows this on its own.
    await ref
        .read(settingsProvider.notifier)
        .updateLastThirdReminderMinutes(minutes);
  }

  Future<void> _showPrayerEndsReminderSheet(int current) async {
    final l = AppLocalizations.of(context);
    SolatifyHaptics.selection();
    final minutes = await showSettingsChoiceSheet<int>(
      context: context,
      title: l.prayerEndsReminderTime,
      selected: current,
      choices: [
        for (final minutes in SettingsState.prayerEndsReminderOptions)
          SettingsChoice(
            value: minutes,
            label: l.prayerEndsReminderAt(minutes),
          ),
      ],
    );
    if (minutes == null) return;
    // The scheduler follows this on its own.
    await ref
        .read(settingsProvider.notifier)
        .updatePrayerEndsReminderMinutes(minutes);
  }

  String _clockTime(int minutes) =>
      context.clockTime(DateTime(2000, 1, 1, 0, minutes));

  Future<void> _showThemeSheet(ThemeMode currentMode) async {
    final l = AppLocalizations.of(context);
    SolatifyHaptics.selection();
    final mode = await showSettingsChoiceSheet<ThemeMode>(
      context: context,
      title: l.appTheme,
      selected: currentMode,
      choices: [
        SettingsChoice(
          value: ThemeMode.light,
          label: l.lightTheme,
          icon: Icons.light_mode_outlined,
        ),
        SettingsChoice(
          value: ThemeMode.dark,
          label: l.darkTheme,
          icon: Icons.dark_mode_outlined,
        ),
        SettingsChoice(
          value: ThemeMode.system,
          label: l.systemTheme,
          icon: Icons.brightness_auto_outlined,
        ),
      ],
    );
    if (mode == null || mode == currentMode || !mounted) return;
    ref.read(settingsProvider.notifier).updateTheme(mode);
  }

  IconData _themeIcon(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return Icons.light_mode_outlined;
      case ThemeMode.dark:
        return Icons.dark_mode_outlined;
      case ThemeMode.system:
        return Icons.brightness_auto_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final l = AppLocalizations.of(context);
    final hasKhatamPart =
        ref.watch(khatamPlanProvider)?.partOn(DateTime.now()) != null;

    final displayMethod =
        calculationMethodLabels[settings.calculationMethod] ??
        settings.calculationMethod;
    final highLatitudeRule = PrayerCalculationService.highLatitudeRuleInUse(
      method: settings.calculationMethod,
      latitude: ref.watch(locationProvider.select((l) => l.latitude)),
      chosen: settings.highLatitudeRule,
    );
    final displayLang = l.languageLabel(settings.language);
    final isAndroid = defaultTargetPlatform == TargetPlatform.android;
    final reliabilityMessage = defaultTargetPlatform == TargetPlatform.iOS
        ? l.iosNotificationReliabilityMessage
        : l.forceStopWarningMessage;
    final openSystemHint = l.isEnglish
        ? 'Opens system settings'
        : 'Membuka pengaturan sistem';

    return Scaffold(
      body: IslamicBackground(
        child: SafeArea(
          child: ResponsiveCenter(
            child: SingleChildScrollView(
              restorationId: 'list',
              physics: const BouncingScrollPhysics(),
              padding: ResponsiveLayout.pagePadding(context).copyWith(
                top: ResponsiveLayout.pageTopGap,
                bottom: ResponsiveLayout.bottomSafeGap,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      l.navSettings,
                      style: TextStyle(
                        color: SolatifyColors.text(context),
                        fontSize: SolatifyType.pageTitle,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: ResponsiveLayout.sectionGap),

                  // General
                  SettingsSectionHeader(
                    title: l.generalSettings,
                    icon: Icons.tune_rounded,
                  ),
                  const SizedBox(height: ResponsiveLayout.itemGap),
                  SettingsGroup(
                    children: [
                      SettingsTile(
                        icon: Icons.calculate_outlined,
                        title: l.calculationMethod,
                        value: displayMethod,
                        onTap: () => _showCalculationMethodSheet(
                          settings.calculationMethod,
                        ),
                      ),
                      SettingsTile(
                        icon: Icons.wb_twilight_rounded,
                        title: l.asrMadhab,
                        value: l.asrMadhabLabel(settings.asrMadhab),
                        onTap: () => _showAsrMadhabSheet(settings.asrMadhab),
                      ),
                      SettingsTile(
                        icon: Icons.nightlight_round,
                        title: l.highLatitudeRule,
                        value: l.highLatitudeRuleLabel(highLatitudeRule),
                        onTap: () => _showHighLatitudeSheet(highLatitudeRule),
                      ),
                      SettingsTile(
                        icon: Icons.calendar_month_outlined,
                        title: l.hijriMonths,
                        value: l.hijriMonthsLabel(settings.hijriMonths),
                        onTap: () => _showHijriMonthsSheet(settings),
                      ),
                      SettingsTile(
                        icon: Icons.event_available_rounded,
                        title: l.hijriAdjustment,
                        value: l.hijriAdjustmentLabel(
                          settings.hijriDayAdjustment,
                        ),
                        onTap: () => _showHijriAdjustmentSheet(
                          settings.hijriDayAdjustment,
                        ),
                      ),
                      SettingsTile(
                        icon: Icons.translate_rounded,
                        title: l.language,
                        value: displayLang,
                        onTap: () => _showLanguageSheet(settings.language),
                      ),
                      SettingsTile(
                        icon: _themeIcon(settings.themeMode),
                        title: l.appTheme,
                        value: l.themeLabel(settings.themeMode),
                        onTap: () => _showThemeSheet(settings.themeMode),
                      ),
                      SettingsTile(
                        icon: Icons.format_size_rounded,
                        title: l.arabicTextSize,
                        value: l.arabicTextSizeScope,
                        onTap: () {
                          SolatifyHaptics.selection();
                          showArabicTextSizeSheet(context);
                        },
                      ),
                      SettingsSwitchTile(
                        icon: Icons.spa_outlined,
                        title: l.excusedDaysSetting,
                        description: l.excusedDaysSettingNote,
                        value: ref.watch(
                          excusedDaysProvider.select((days) => days.enabled),
                        ),
                        onChanged: (enabled) {
                          SolatifyHaptics.light();
                          ref
                              .read(excusedDaysProvider.notifier)
                              .setEnabled(enabled);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: ResponsiveLayout.sectionGap),

                  // Adhan notifications
                  SettingsSectionHeader(
                    title: l.isEnglish
                        ? 'ADHAN NOTIFICATIONS'
                        : 'NOTIFIKASI ADZAN',
                    icon: Icons.notifications_none_rounded,
                  ),
                  const SizedBox(height: ResponsiveLayout.itemGap),
                  SettingsGroup(
                    children: [
                      Column(
                        children: [
                          SettingsSwitchTile(
                            icon: settings.adhanNotificationsEnabled
                                ? Icons.notifications_active_outlined
                                : Icons.notifications_off_outlined,
                            title: l.automaticAdhanNotifications,
                            description:
                                l.automaticAdhanNotificationsDescription,
                            value: settings.adhanNotificationsEnabled,
                            onChanged: (enabled) {
                              SolatifyHaptics.light();
                              _toggleAdhanNotifications(context, ref, enabled);
                            },
                          ),
                          const AdhanProblemNotice(
                            margin: EdgeInsets.fromLTRB(
                              SolatifySpacing.sm,
                              0,
                              SolatifySpacing.sm,
                              SolatifySpacing.sm,
                            ),
                          ),
                        ],
                      ),
                      _NotificationV2Controls(
                        settings: settings,
                        onPrayerChanged: (prayerKey, enabled) async {
                          await ref
                              .read(settingsProvider.notifier)
                              .updateEnabledPrayerNotification(
                                prayerKey,
                                enabled,
                              );
                          await ref
                              .read(notificationSchedulerProvider.notifier)
                              .refreshSchedules(force: true);
                        },
                        onReminderChanged: (minutes) async {
                          await ref
                              .read(settingsProvider.notifier)
                              .updatePreNotificationMinutes(minutes);
                          await ref
                              .read(notificationSchedulerProvider.notifier)
                              .refreshSchedules(force: true);
                        },
                        // The scheduler follows these two on its own.
                        onSuhoorReminderChanged: ref
                            .read(settingsProvider.notifier)
                            .updateSuhoorReminderMinutes,
                        onSuhoorRingsChanged: ref
                            .read(settingsProvider.notifier)
                            .updateSuhoorRings,
                        onSoundModeChanged: (mode) async {
                          await ref
                              .read(settingsProvider.notifier)
                              .updateNotificationSoundMode(mode);
                          await ref
                              .read(notificationSchedulerProvider.notifier)
                              .refreshSchedules(force: true);
                        },
                      ),
                      SettingsTile(
                        icon: Icons.send_outlined,
                        title: l.sendTestNotificationTitle,
                        value: l.sendTestNotificationSubtitle,
                        onTap: () async {
                          SolatifyHaptics.selection();
                          await _sendTestNotification(context, ref);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: ResponsiveLayout.sectionGap),

                  // Other reminders
                  SettingsSectionHeader(
                    title: l.extraRemindersTitle,
                    icon: Icons.notifications_paused_outlined,
                    description: settings.adhanNotificationsEnabled
                        ? null
                        : l.extraRemindersNeedNotifications,
                  ),
                  const SizedBox(height: ResponsiveLayout.itemGap),
                  SettingsGroup(
                    children: [
                      for (final reminder in _extraReminders)
                        SettingsSwitchTile(
                          icon: switch (reminder) {
                            ExtraReminder.morningDhikr =>
                              Icons.wb_sunny_outlined,
                            ExtraReminder.eveningDhikr =>
                              Icons.wb_twilight_rounded,
                            ExtraReminder.kahf => Icons.menu_book_outlined,
                            ExtraReminder.voluntaryFast =>
                              Icons.nightlight_outlined,
                            ExtraReminder.yearlyFasts => Icons.event_outlined,
                            ExtraReminder.whiteDaysFast =>
                              Icons.brightness_1_outlined,
                            ExtraReminder.khatam => Icons.flag_outlined,
                            ExtraReminder.lastThird => Icons.dark_mode_outlined,
                            ExtraReminder.prayerEnds =>
                              Icons.hourglass_bottom_rounded,
                          },
                          title: l.extraReminderName(reminder),
                          description:
                              reminder == ExtraReminder.khatam && !hasKhatamPart
                              ? l.khatamReminderNeedsTarget
                              : l.extraReminderTime(reminder),
                          value: settings.extraReminders.contains(reminder),
                          onChanged:
                              !settings.adhanNotificationsEnabled ||
                                  (reminder == ExtraReminder.khatam &&
                                      !hasKhatamPart)
                              ? null
                              // The scheduler follows this on its own.
                              : (enabled) {
                                  SolatifyHaptics.light();
                                  ref
                                      .read(settingsProvider.notifier)
                                      .setExtraReminder(reminder, enabled);
                                },
                        ),
                      if (settings.adhanNotificationsEnabled &&
                          hasKhatamPart &&
                          settings.extraReminders.contains(
                            ExtraReminder.khatam,
                          ))
                        SettingsTile(
                          icon: Icons.schedule_rounded,
                          title: l.khatamReminderTime,
                          value: _clockTime(settings.khatamReminderMinutes),
                          highlightValue: true,
                          onTap: () => _chooseKhatamReminderTime(
                            settings.khatamReminderMinutes,
                          ),
                        ),
                      if (settings.adhanNotificationsEnabled &&
                          settings.extraReminders.contains(
                            ExtraReminder.lastThird,
                          ))
                        SettingsTile(
                          icon: Icons.schedule_rounded,
                          title: l.lastThirdReminderTime,
                          value: l.lastThirdReminderAt(
                            settings.lastThirdReminderMinutes,
                          ),
                          highlightValue: true,
                          onTap: () => _showLastThirdReminderSheet(
                            settings.lastThirdReminderMinutes,
                          ),
                        ),
                      if (settings.adhanNotificationsEnabled &&
                          settings.extraReminders.contains(
                            ExtraReminder.prayerEnds,
                          ))
                        SettingsTile(
                          icon: Icons.schedule_rounded,
                          title: l.prayerEndsReminderTime,
                          value: l.prayerEndsReminderAt(
                            settings.prayerEndsReminderMinutes,
                          ),
                          highlightValue: true,
                          onTap: () => _showPrayerEndsReminderSheet(
                            settings.prayerEndsReminderMinutes,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: ResponsiveLayout.sectionGap),

                  // Reliability
                  SettingsSectionHeader(
                    title: l.notificationReliability,
                    icon: Icons.verified_user_outlined,
                  ),
                  const SizedBox(height: ResponsiveLayout.itemGap),
                  SettingsGroup(
                    children: [
                      SettingsTile(
                        icon: Icons.info_outline_rounded,
                        iconColor: SolatifyColors.warning(context),
                        title: l.forceStopWarningTitle,
                        value: reliabilityMessage,
                      ),
                      _buildSettingsShortcutTile(
                        title: l.openNotificationPermission,
                        icon: Icons.notifications_active_outlined,
                        hint: openSystemHint,
                        onTap: () => NotificationService()
                            .openPlatformNotificationSettings(),
                      ),
                      if (isAndroid)
                        _buildSettingsShortcutTile(
                          title: l.openBatterySettings,
                          icon: Icons.battery_saver_outlined,
                          hint: openSystemHint,
                          onTap: () => NotificationService()
                              .openAndroidBatteryOptimizationSettings(),
                        ),
                    ],
                  ),
                  const SizedBox(height: ResponsiveLayout.sectionGap),

                  // Prayer time correction
                  SettingsSectionHeader(
                    title: l.prayerTimeCorrection,
                    icon: Icons.more_time_rounded,
                    description: l.adjustOffsetHint,
                  ),
                  const SizedBox(height: ResponsiveLayout.itemGap),
                  if (_showIhtiyatNotice(settings)) ...[
                    _buildIhtiyatNotice(),
                    const SizedBox(height: ResponsiveLayout.itemGap),
                  ],
                  SettingsGroup(
                    children: [
                      for (final prayer in PrayerOffsetType.values)
                        _buildOffsetTile(
                          prayer,
                          settings.prayerOffsets[prayer.key] ?? 0,
                        ),
                    ],
                  ),
                  // The notice card has its own reset button.
                  if (hasActivePrayerOffsets(settings.prayerOffsets) &&
                      !_showIhtiyatNotice(settings)) ...[
                    const SizedBox(height: ResponsiveLayout.itemGap),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: _resetPrayerOffsets,
                        icon: const Icon(
                          Icons.restart_alt_rounded,
                          size: SolatifyIconSize.inline,
                        ),
                        label: Text(
                          l.isEnglish
                              ? 'Reset all corrections'
                              : 'Kembalikan semua koreksi',
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: ResponsiveLayout.sectionGap),
                  const BackupSection(),
                  const SizedBox(height: ResponsiveLayout.sectionGap),
                  SettingsGroup(
                    children: [
                      SettingsTile(
                        icon: Icons.privacy_tip_outlined,
                        title: l.privacyTitle,
                        value: l.privacyEntryNote,
                        onTap: () => context.go(AppRoutes.privacy),
                      ),
                      SettingsTile(
                        icon: Icons.record_voice_over_outlined,
                        title: l.adhanRecordingsTitle,
                        value: l.adhanRecordingsEntryNote,
                        onTap: () => context.go(AppRoutes.adhanRecordings),
                      ),
                      const VersionTile(),
                      if (ref.watch(looksForUpdatesProvider))
                        const UpdateTile(),
                    ],
                  ),
                  const SizedBox(height: ResponsiveLayout.bottomSafeGap),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSettingsShortcutTile({
    required String title,
    required IconData icon,
    required String hint,
    required Future<bool> Function() onTap,
  }) {
    return SettingsTile(
      icon: icon,
      title: title,
      value: hint,
      trailing: ExcludeSemantics(
        child: Icon(
          Icons.open_in_new_rounded,
          color: SolatifyColors.subtle(context),
          size: SolatifyIconSize.inline + 2,
        ),
      ),
      onTap: () async {
        SolatifyHaptics.selection();
        final opened = await onTap();
        if (opened || !mounted) return;

        final l = AppLocalizations.of(context);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l.notificationPermissionError)));
      },
    );
  }

  /// Kemenag times now include ihtiyat. Users who added minutes by hand to
  /// match Kemenag would now be that much later, so tell them once.
  bool _showIhtiyatNotice(SettingsState settings) =>
      !settings.ihtiyatNoticeDismissed &&
      hasActivePrayerOffsets(settings.prayerOffsets) &&
      PrayerCalculationService.standardFor(settings.calculationMethod) ==
          PrayerMethodStandard.kemenag;

  Widget _buildIhtiyatNotice() {
    final l = AppLocalizations.of(context);
    return GlassContainer(
      borderRadius: SolatifyRadius.lg,
      borderColor: SolatifyColors.warning(context).withValues(alpha: 0.45),
      padding: ResponsiveLayout.cardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: SolatifyIconSize.cardIcon,
                color: SolatifyColors.warning(context),
              ),
              const SizedBox(width: SolatifySpacing.sm),
              Expanded(
                child: Text(
                  l.isEnglish
                      ? 'Kemenag times now include the official ihtiyat '
                            '(2 to 3 minutes). If you added minutes yourself '
                            'to match Kemenag, set those corrections back to '
                            '0 so prayers are not later than the official '
                            'schedule.'
                      : 'Jadwal Kemenag kini sudah termasuk ihtiyat resmi '
                            '(2 sampai 3 menit). Kalau dulu kamu menambah '
                            'menit sendiri supaya sama dengan Kemenag, '
                            'kembalikan koreksinya ke 0 agar waktu salat tidak '
                            'lebih lambat dari jadwal resmi.',
                  style: TextStyle(
                    color: SolatifyColors.text(context),
                    fontSize: SolatifyType.body,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: SolatifySpacing.sm),
          Wrap(
            spacing: SolatifySpacing.sm,
            children: [
              TextButton(
                onPressed: _resetPrayerOffsets,
                child: Text(
                  l.isEnglish
                      ? 'Reset all corrections'
                      : 'Kembalikan semua koreksi',
                ),
              ),
              TextButton(
                onPressed: _dismissIhtiyatNotice,
                child: Text(l.isEnglish ? 'Keep my corrections' : 'Biarkan'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _dismissIhtiyatNotice() async {
    SolatifyHaptics.selection();
    try {
      await ref.read(settingsProvider.notifier).dismissIhtiyatNotice();
    } catch (e) {
      debugPrint('Error saving ihtiyat notice state: $e');
    }
  }

  Widget _buildOffsetTile(PrayerOffsetType prayer, int offset) {
    final l = AppLocalizations.of(context);
    final prayerName = l.prayerName(prayer.key);

    return SettingsTile(
      icon: prayer.icon,
      title: l.prayerCorrectionTitle(prayerName),
      value: formatPrayerOffset(l, offset),
      highlightValue: offset != 0,
      semanticHint: l.setPrayerOffset(prayerName),
      onTap: () => _showPrayerOffsetDialog(prayer, offset),
    );
  }

  Future<void> _toggleAdhanNotifications(
    BuildContext context,
    WidgetRef ref,
    bool enabled,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final l = AppLocalizations.of(context);

    try {
      if (!enabled) {
        // Turning the adhan off only cancels this app's prayer alarms; it
        // must not send users to the system settings, where they might turn
        // off all of the app's notifications.
        await ref
            .read(notificationSchedulerProvider.notifier)
            .cancelAllNotifications();
        await ref
            .read(settingsProvider.notifier)
            .updateAdhanNotificationsEnabled(false);
        return;
      }

      // Asks only when permission is missing. The switch goes on also after
      // a no: the notice below it then says what is missing, and the adhan
      // starts by itself once the phone allows it.
      await NotificationService().ensureNotificationPermission();
      await ref
          .read(settingsProvider.notifier)
          .updateAdhanNotificationsEnabled(true);
      await ref
          .read(notificationSchedulerProvider.notifier)
          .refreshSchedules(force: true);
    } catch (e) {
      debugPrint('Error toggling automatic adhan notifications: $e');
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text(l.notificationPermissionError)),
      );
    }
  }

  Future<void> _sendTestNotification(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final l = AppLocalizations.of(context);
    final notificationService = NotificationService();

    try {
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        final granted = await notificationService.requestIosPermissions();
        if (!granted) {
          await notificationService.openPlatformNotificationSettings();
          if (!mounted) return;
          messenger.showSnackBar(
            SnackBar(content: Text(l.notificationPermissionSettingsHint)),
          );
          return;
        }
      }

      messenger.showSnackBar(
        SnackBar(content: Text(l.sendTestNotificationInProgress)),
      );

      await notificationService.showTestNotification();
      await ref
          .read(notificationSchedulerProvider.notifier)
          .refreshSchedules(force: true);
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text(l.notificationHealthTestSent)),
      );
    } catch (e) {
      debugPrint('Error sending test notification: $e');
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text(l.notificationPermissionError)),
      );
    }
  }
}
