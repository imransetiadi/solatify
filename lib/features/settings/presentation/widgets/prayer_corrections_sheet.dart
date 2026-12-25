import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/widgets/sheet_name.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_timezone_service.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/prayer_offsets.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/settings/domain/entities/settings_state.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';
import 'package:solatify/features/settings/presentation/widgets/prayer_offset_dialog.dart';
import 'package:solatify/features/settings/presentation/widgets/settings_tiles.dart';

/// The minutes by which the user moves each prayer, to match their mosque.
Future<void> showPrayerCorrectionsSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _PrayerCorrectionsSheet(),
    );

/// Asks first, then sets every correction back to 0.
Future<void> resetPrayerCorrections(BuildContext context, WidgetRef ref) async {
  final l = AppLocalizations.of(context);
  final settings = ref.read(settingsProvider.notifier);
  final title = l.isEnglish
      ? 'Reset all corrections?'
      : 'Kembalikan semua koreksi?';
  SolatifyHaptics.selection();
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      scrollable: true,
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
  if (confirmed != true) return;
  try {
    await settings.resetPrayerOffsets();
  } catch (e) {
    debugPrint('Error resetting prayer offsets: $e');
  }
}

class _PrayerCorrectionsSheet extends ConsumerWidget {
  const _PrayerCorrectionsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final offsets = ref.watch(settingsProvider.select((s) => s.prayerOffsets));

    return SheetName(
      name: l.prayerTimeCorrection,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            SolatifySpacing.lg,
            0,
            SolatifySpacing.lg,
            SolatifySpacing.xl,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  l.prayerTimeCorrection,
                  style: TextStyle(
                    color: SolatifyColors.text(context),
                    fontSize: SolatifyType.pageTitle,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: SolatifySpacing.xs),
              Text(
                l.adjustOffsetHint,
                style: TextStyle(
                  color: SolatifyColors.muted(context),
                  fontSize: SolatifyType.caption,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: SolatifySpacing.md),
              SettingsGroup(
                children: [
                  for (final prayer in prayerOffsetKeys)
                    _tile(context, ref, l, prayer, offsets[prayer] ?? 0),
                ],
              ),
              if (hasActivePrayerOffsets(offsets)) ...[
                const SizedBox(height: SolatifySpacing.sm),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: () => resetPrayerCorrections(context, ref),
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
            ],
          ),
        ),
      ),
    );
  }

  Widget _tile(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l,
    String prayer,
    int offset,
  ) {
    final name = l.prayerName(prayer);
    return SettingsTile(
      icon: switch (prayer) {
        'subuh' => Icons.wb_twilight_rounded,
        'dzuhur' => Icons.wb_sunny_outlined,
        'ashar' => Icons.filter_drama_outlined,
        'magrib' => Icons.nights_stay_outlined,
        _ => Icons.bedtime_outlined,
      },
      title: l.prayerCorrectionTitle(name),
      value: formatPrayerOffset(l, offset),
      highlightValue: offset != 0,
      semanticHint: l.setPrayerOffset(name),
      onTap: () => _change(context, ref, prayer, offset),
    );
  }

  Future<void> _change(
    BuildContext context,
    WidgetRef ref,
    String prayer,
    int current,
  ) async {
    final l = AppLocalizations.of(context);
    final settings = ref.read(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    SolatifyHaptics.selection();
    final offset = await showPrayerOffsetDialog(
      context: context,
      title: l.setPrayerOffset(l.prayerName(prayer)),
      prayerKey: prayer,
      initialOffset: current,
      standardTimes: _standardTimesToday(ref, settings),
      offsets: settings.prayerOffsets,
    );
    if (offset == null || offset == current) return;
    try {
      await notifier.updatePrayerOffsets(prayer, offset);
    } catch (e) {
      debugPrint('Error saving prayer offset: $e');
    }
  }

  /// Today's times for the saved location and method, without any manual
  /// correction, so the dialog can preview and validate a new value.
  /// Null when they cannot be calculated; the dialog then edits blind.
  Map<String, DateTime>? _standardTimesToday(
    WidgetRef ref,
    SettingsState settings,
  ) {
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
}
