import 'package:flutter/material.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/widgets/solatify_state_view.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/manual_location_dialog.dart';

/// The days [NoPrayerTimesNotice] speaks of.
enum NoPrayerTimesDays { today, fromTomorrow, chosenDate }

/// Says why there are no prayer times: near the poles the sun does not rise in
/// winter and does not set in summer. Which times to follow then is for the
/// scholars and the local mosque, so none are made up here.
class NoPrayerTimesNotice extends StatelessWidget {
  const NoPrayerTimesNotice({
    super.key,
    required this.city,
    required this.days,
  });

  final String city;
  final NoPrayerTimesDays days;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return SolatifyStateView.empty(
      icon: Icons.wb_twilight_rounded,
      title: l.noPrayerTimesTitle,
      description: switch (days) {
        NoPrayerTimesDays.today => l.noPrayerTimesToday(city),
        NoPrayerTimesDays.fromTomorrow => l.noPrayerTimesFromTomorrow(city),
        NoPrayerTimesDays.chosenDate => l.noPrayerTimesOnDate(city),
      },
      actionLabel: l.chooseCity,
      actionIcon: Icons.location_city_rounded,
      onAction: () {
        SolatifyHaptics.selection();
        showManualLocationDialog(context);
      },
    );
  }
}
