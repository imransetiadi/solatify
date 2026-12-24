import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/prayer_offsets.dart';
import 'package:solatify/features/settings/domain/entities/settings_state.dart';

/// The user's own corrections, such as "Subuh +2 menit".
List<String> manualCorrections(AppLocalizations l, SettingsState settings) => [
  for (final key in prayerOffsetKeys)
    if (settings.prayerOffsets[key] case final minutes? when minutes != 0)
      '${l.prayerName(key)} ${minutes > 0 ? '+' : ''}$minutes ${l.minutes}',
];

/// What the times include beyond the method, one sentence each.
List<String> scheduleFootnote(AppLocalizations l, SettingsState settings) {
  final corrections = manualCorrections(l, settings);
  return [
    if (PrayerCalculationService.standardFor(settings.calculationMethod) ==
        PrayerMethodStandard.kemenag)
      l.isEnglish
          ? 'Kemenag method, including the official ihtiyat.'
          : 'Metode Kemenag, sudah termasuk ihtiyat resmi.',
    if (corrections.isNotEmpty)
      l.isEnglish
          ? 'Your corrections: ${corrections.join(', ')}.'
          : 'Koreksi manualmu: ${corrections.join(', ')}.',
  ];
}
