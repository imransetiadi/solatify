import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/widgets/glass_container.dart';
import 'package:solatify/core/widgets/responsive_layout.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';

/// Ramadan card: the two times a fasting person plans the day around.
/// Both come straight from the calculated Fajr and Maghrib, so they follow
/// the chosen method and corrections like the prayer list.
class RamadanCard extends StatelessWidget {
  const RamadanCard({super.key, required this.subuh, required this.magrib});

  final DateTime subuh;
  final DateTime magrib;

  /// Whether [day] is in Ramadan once the user's Hijri day adjustment is
  /// applied.
  static bool shows(DateTime day, {int hijriDayAdjustment = 0}) =>
      PrayerCalculationService.isRamadan(
        day.add(Duration(days: hijriDayAdjustment)),
      );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final fmt = DateFormat('HH:mm');
    final style = TextStyle(
      color: SolatifyColors.text(context),
      fontSize: SolatifyType.body,
      height: 1.5,
    );
    return GlassContainer(
      borderRadius: SolatifyRadius.lg,
      padding: ResponsiveLayout.cardPadding,
      child: Semantics(
        container: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l.ramadanTitle,
              style: style.copyWith(fontWeight: FontWeight.w700),
            ),
            Text(l.ramadanSuhoorEnds(fmt.format(subuh)), style: style),
            Text(l.ramadanIftar(fmt.format(magrib)), style: style),
          ],
        ),
      ),
    );
  }
}
