import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/core/widgets/glass_container.dart';
import 'package:solatify/core/widgets/responsive_layout.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/features/prayer_schedule/domain/services/ramadan_moment.dart';

/// Ramadan card: the two times a fasting person plans the day around.
/// Both come straight from the calculated Fajr and Maghrib, so they follow
/// the chosen method and corrections like the prayer list.
class RamadanCard extends StatelessWidget {
  const RamadanCard({
    super.key,
    required this.day,
    required this.subuh,
    required this.magrib,
  }) : _goal = null,
       _remaining = null,
       _isTomorrow = false;

  /// The card with a countdown, for the day under way.
  RamadanCard.live(RamadanMoment moment, {super.key})
    : day = moment.day,
      subuh = moment.fajr,
      magrib = moment.maghrib,
      _goal = moment.goal,
      _remaining = moment.remaining,
      _isTomorrow = moment.isTomorrow;

  /// Day of Ramadan, from 1.
  final int day;
  final DateTime subuh;
  final DateTime magrib;
  final RamadanGoal? _goal;
  final Duration? _remaining;
  final bool _isTomorrow;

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
              l.ramadanTitle(day, isTomorrow: _isTomorrow),
              style: style.copyWith(fontWeight: FontWeight.w700),
            ),
            if ((_goal, _remaining) case (final goal?, final remaining?))
              Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: SolatifySpacing.xs,
                ),
                child: Text(
                  switch (goal) {
                    RamadanGoal.suhoorEnds => l.ramadanSuhoorEndsIn(remaining),
                    RamadanGoal.iftar => l.ramadanIftarIn(remaining),
                  },
                  style: style.copyWith(
                    color: AppTheme.readableAccent(context),
                    fontSize: SolatifyType.cardTitle,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            Text(l.ramadanSuhoorEnds(fmt.format(subuh)), style: style),
            Text(l.ramadanIftar(fmt.format(magrib)), style: style),
            if (day == 1)
              Padding(
                padding: const EdgeInsets.only(top: SolatifySpacing.xs),
                child: Text(
                  l.ramadanStartNote,
                  style: style.copyWith(
                    color: SolatifyColors.muted(context),
                    fontSize: SolatifyType.caption,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
