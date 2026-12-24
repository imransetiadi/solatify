import 'package:flutter/material.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/widgets/glass_container.dart';
import 'package:solatify/core/widgets/responsive_layout.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/features/prayer_schedule/domain/services/ramadan_end.dart';

/// Asks whether the day after the 29th fast is the 30th or Eid where the
/// user lives. The answer stays to be seen and changed until that day ends.
class RamadanEndCard extends StatelessWidget {
  const RamadanEndCard({super.key, required this.end, required this.onAnswer});

  final RamadanEnd end;

  /// Called with 29 or 30 days, or null to be asked again.
  final ValueChanged<int?> onAnswer;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final length = end.length;
    void answer(int? days) {
      SolatifyHaptics.selection();
      onAnswer(days);
    }

    Widget button(String label, int? days) => OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, SolatifyTapTarget.min),
      ),
      onPressed: () => answer(days),
      child: Text(label),
    );

    return GlassContainer(
      borderRadius: SolatifyRadius.lg,
      padding: ResponsiveLayout.cardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(
              length == null
                  ? l.ramadanEndQuestion(isTomorrow: end.isTomorrow)
                  : l.ramadanEndAnswer(length, isTomorrow: end.isTomorrow),
              style: TextStyle(
                color: SolatifyColors.text(context),
                fontSize: SolatifyType.body,
                fontWeight: FontWeight.w700,
                height: 1.4,
              ),
            ),
          ),
          if (length == null) ...[
            const SizedBox(height: SolatifySpacing.xs),
            Text(
              l.ramadanEndHint,
              style: TextStyle(
                color: SolatifyColors.muted(context),
                fontSize: SolatifyType.caption,
                height: 1.5,
              ),
            ),
          ],
          const SizedBox(height: SolatifySpacing.sm),
          Wrap(
            spacing: SolatifySpacing.sm,
            children: length == null
                ? [
                    button(l.ramadanEndStillFasting, 30),
                    button(l.ramadanEndIsEid(isTomorrow: end.isTomorrow), 29),
                  ]
                : [button(l.ramadanEndChange, null)],
          ),
        ],
      ),
    );
  }
}
