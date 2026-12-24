import 'package:flutter/material.dart';
import 'package:solatify/core/widgets/glass_container.dart';
import 'package:solatify/core/widgets/responsive_layout.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';

/// Ways to work out the prayer times, side by side with the times they give.
class TimesChoiceCard extends StatelessWidget {
  const TimesChoiceCard({
    super.key,
    required this.title,
    required this.note,
    required this.choices,
  });

  final String title;
  final String note;
  final List<TimesChoice> choices;

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      borderRadius: SolatifyRadius.lg,
      padding: ResponsiveLayout.cardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              title,
              style: TextStyle(
                color: SolatifyColors.text(context),
                fontSize: SolatifyType.cardTitle,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: SolatifySpacing.xs),
          Text(
            note,
            style: TextStyle(
              color: SolatifyColors.muted(context),
              fontSize: SolatifyType.caption,
              height: 1.4,
            ),
          ),
          for (final choice in choices)
            Padding(
              padding: const EdgeInsets.only(top: SolatifySpacing.sm),
              child: choice,
            ),
        ],
      ),
    );
  }
}

/// One of the answers of a [TimesChoiceCard].
class TimesChoice extends StatelessWidget {
  const TimesChoice({
    super.key,
    required this.label,
    required this.onTap,
    this.times,
    this.note,
    this.isCurrent = false,
  });

  final String label;
  final String? times;
  final String? note;
  final bool isCurrent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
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
            label,
            style: TextStyle(
              color: SolatifyColors.accent(context),
              fontSize: SolatifyType.body,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (times case final times?)
            Text(
              times,
              style: TextStyle(
                color: SolatifyColors.text(context),
                fontSize: SolatifyType.body,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          if (note case final note?)
            Text(
              note,
              style: TextStyle(
                color: SolatifyColors.muted(context),
                fontSize: SolatifyType.caption,
                height: 1.4,
              ),
            ),
        ],
      ),
    );
  }
}
