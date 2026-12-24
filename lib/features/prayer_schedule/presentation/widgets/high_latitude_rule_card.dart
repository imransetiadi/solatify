import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/utils/clock_time.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';
import 'package:solatify/features/prayer_schedule/domain/services/high_latitude_night.dart';
import 'package:solatify/features/prayer_schedule/presentation/high_latitude_nights_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/times_choice_card.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

/// On a [day] when Isha and Fajr begin together: what each high-latitude rule
/// makes of that night. Takes no room on other days. It changes nothing by
/// itself; a tap on a rule, also on the present one, is the answer and takes
/// the card away for good.
class HighLatitudeRuleCard extends ConsumerWidget {
  const HighLatitudeRuleCard({
    super.key,
    required this.day,
    this.margin = EdgeInsets.zero,
  });

  final DateTime day;

  /// Around the card, and not there when the card is not.
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nights = ref.watch(highLatitudeNightsProvider(day));
    if (nights == null) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final current = HighLatitudeRuleKey.fromKey(
      ref.watch(settingsProvider.select((s) => s.highLatitudeRule)),
    );
    final recommended = recommendedHighLatitudeRule(
      ref.watch(locationProvider.select((place) => place.latitude)),
    );
    return Padding(
      padding: margin,
      child: TimesChoiceCard(
        title: l.ishaFajrTogetherTitle,
        note: l.ishaFajrTogetherNote,
        choices: [
          for (final MapEntry(key: rule, value: night) in nights.entries)
            TimesChoice(
              label: rule == current
                  ? l.ruleInUse(l.highLatitudeRuleLabel(rule.key))
                  : l.highLatitudeRuleLabel(rule.key),
              times:
                  '${l.prayerName('isya')} ${context.clockTime(night.isha)}, '
                  '${l.prayerName('subuh')} ${context.clockTime(night.fajr)}',
              note: rule == recommended ? l.highLatitudeRuleRecommended : null,
              isCurrent: rule == current,
              onTap: () {
                SolatifyHaptics.selection();
                ref
                    .read(settingsProvider.notifier)
                    .updateHighLatitudeRule(rule.key);
              },
            ),
        ],
      ),
    );
  }
}
