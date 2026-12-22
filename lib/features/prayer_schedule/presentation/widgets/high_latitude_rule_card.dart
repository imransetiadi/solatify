import 'package:adhan/adhan.dart' show HighLatitudeRule;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/widgets/glass_container.dart';
import 'package:solatify/core/widgets/responsive_layout.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';
import 'package:solatify/features/prayer_schedule/domain/services/high_latitude_night.dart';
import 'package:solatify/features/prayer_schedule/presentation/high_latitude_nights_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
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
      child: GlassContainer(
        borderRadius: SolatifyRadius.lg,
        padding: ResponsiveLayout.cardPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                l.ishaFajrTogetherTitle,
                style: TextStyle(
                  color: SolatifyColors.text(context),
                  fontSize: SolatifyType.cardTitle,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: SolatifySpacing.xs),
            Text(
              l.ishaFajrTogetherNote,
              style: TextStyle(
                color: SolatifyColors.muted(context),
                fontSize: SolatifyType.caption,
                height: 1.4,
              ),
            ),
            for (final MapEntry(key: rule, value: night) in nights.entries)
              Padding(
                padding: const EdgeInsets.only(top: SolatifySpacing.sm),
                child: _RuleButton(
                  rule: rule,
                  night: night,
                  isCurrent: rule == current,
                  isRecommended: rule == recommended,
                  onTap: () {
                    SolatifyHaptics.selection();
                    ref
                        .read(settingsProvider.notifier)
                        .updateHighLatitudeRule(rule.key);
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _RuleButton extends StatelessWidget {
  const _RuleButton({
    required this.rule,
    required this.night,
    required this.isCurrent,
    required this.isRecommended,
    required this.onTap,
  });

  final HighLatitudeRule rule;
  final IshaAndFajr night;
  final bool isCurrent;
  final bool isRecommended;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final time = DateFormat('HH:mm');
    final muted = TextStyle(
      color: SolatifyColors.muted(context),
      fontSize: SolatifyType.caption,
      height: 1.4,
    );
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, SolatifyTapTarget.min),
        alignment: AlignmentDirectional.centerStart,
        padding: const EdgeInsets.symmetric(
          horizontal: SolatifySpacing.md,
          vertical: SolatifySpacing.sm,
        ),
        side: BorderSide(
          color: isCurrent
              ? SolatifyColors.borderStrong(context)
              : SolatifyColors.border(context),
        ),
        shape: const RoundedRectangleBorder(borderRadius: SolatifyRadius.icon),
      ),
      onPressed: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isCurrent
                ? l.ruleInUse(l.highLatitudeRuleLabel(rule.key))
                : l.highLatitudeRuleLabel(rule.key),
            style: TextStyle(
              color: SolatifyColors.accent(context),
              fontSize: SolatifyType.body,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            '${l.prayerName('isya')} ${time.format(night.isha)}, '
            '${l.prayerName('subuh')} ${time.format(night.fajr)}',
            style: TextStyle(
              color: SolatifyColors.text(context),
              fontSize: SolatifyType.body,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (isRecommended) Text(l.highLatitudeRuleRecommended, style: muted),
        ],
      ),
    );
  }
}
