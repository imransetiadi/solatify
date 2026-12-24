import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_timezone_service.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/calculation_method_options.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/settings/data/app_details.dart';
import 'package:solatify/features/settings/domain/entities/settings_state.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';
import 'package:solatify/features/settings/presentation/widgets/settings_tiles.dart';

final appDetailsProvider = FutureProvider<AppDetails>(
  (ref) => AppDetails.load(),
);

/// What a bug report about prayer times needs, one fact per line. The place
/// itself is left out: the user may post this where others read it.
String bugReportDetails(
  AppLocalizations l, {
  required AppDetails app,
  required SettingsState settings,
  required double latitude,
  required String placeTimezone,
  required String? phoneTimezone,
}) {
  final corrections = [
    for (final MapEntry(:key, value: minutes) in settings.prayerOffsets.entries)
      if (minutes != 0)
        '${l.prayerName(key)} ${minutes > 0 ? '+' : ''}$minutes',
  ];
  final method = settings.calculationMethod;
  final highLatitudeRule = PrayerCalculationService.highLatitudeRuleInUse(
    method: method,
    latitude: latitude,
    chosen: settings.highLatitudeRule,
  );
  return [
    'Solatify ${app.version}',
    if (app.device.isNotEmpty) app.device,
    '${l.language}: ${l.locale.languageCode}',
    '${l.calculationMethod}: ${calculationMethodLabels[method] ?? method}',
    '${l.asrMadhab}: ${l.asrMadhabLabel(settings.asrMadhab)}',
    '${l.highLatitudeRule}: '
        '${l.highLatitudeRuleLabel(highLatitudeRule)}',
    '${l.correctionsInMinutes}: '
        '${corrections.isEmpty ? '0' : corrections.join(', ')}',
    '${l.scheduleTimezone}: $placeTimezone',
    if (phoneTimezone != null) '${l.phoneTimezone}: $phoneTimezone',
  ].join('\n');
}

/// The version of the app. A tap copies it for a bug report, with the
/// settings that decide the prayer times.
class VersionTile extends ConsumerWidget {
  const VersionTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final app = ref.watch(appDetailsProvider).valueOrNull;
    if (app == null) return SettingsTile(icon: _icon, title: l.appVersion(''));
    return SettingsTile(
      icon: _icon,
      title: l.appVersion(app.version),
      value: l.copyForBugReport,
      trailing: ExcludeSemantics(
        child: Icon(
          Icons.copy_rounded,
          color: SolatifyColors.subtle(context),
          size: SolatifyIconSize.inline + 2,
        ),
      ),
      onTap: () async {
        SolatifyHaptics.selection();
        final messenger = ScaffoldMessenger.of(context);
        final location = ref.read(locationProvider);
        await Clipboard.setData(
          ClipboardData(
            text: bugReportDetails(
              l,
              app: app,
              settings: ref.read(settingsProvider),
              latitude: location.latitude,
              placeTimezone: PrayerTimezoneService.forLocation(location),
              phoneTimezone: PrayerTimezoneService.deviceTimezone,
            ),
          ),
        );
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(l.copiedForBugReport)));
      },
    );
  }

  static const _icon = Icons.info_outline_rounded;
}
