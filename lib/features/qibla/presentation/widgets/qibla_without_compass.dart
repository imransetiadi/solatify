import 'package:flutter/material.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/core/widgets/glass_container.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';

/// Name of the nearest of the eight compass points for a [bearing] measured
/// in degrees clockwise from north.
String compassPointName(double bearing, {required bool isEnglish}) {
  const indonesian = [
    'Utara',
    'Timur Laut',
    'Timur',
    'Tenggara',
    'Selatan',
    'Barat Daya',
    'Barat',
    'Barat Laut',
  ];
  const english = [
    'North',
    'Northeast',
    'East',
    'Southeast',
    'South',
    'Southwest',
    'West',
    'Northwest',
  ];
  final index = ((bearing % 360) / 45).round() % 8;
  return (isEnglish ? english : indonesian)[index];
}

/// Says which real-world direction the top of the phone has to point to for
/// the fixed dial below it to be right.
class QiblaReferenceLabel extends StatelessWidget {
  const QiblaReferenceLabel({super.key, required this.isEnglish});

  final bool isEnglish;

  @override
  Widget build(BuildContext context) {
    final color = SolatifyColors.text(context);
    return ExcludeSemantics(
      child: Column(
        children: [
          Icon(
            Icons.arrow_upward_rounded,
            color: AppTheme.readableAccent(context),
            size: SolatifyIconSize.cardIcon,
          ),
          Text(
            isEnglish
                ? 'Point the top of the phone North'
                : 'Arahkan sisi atas HP ke Utara',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: SolatifyType.cardTitle,
            ),
          ),
        ],
      ),
    );
  }
}

/// How to find the Qibla with the fixed dial on a phone without a compass.
class QiblaWithoutCompassSteps extends StatelessWidget {
  const QiblaWithoutCompassSteps({super.key, required this.isEnglish});

  final bool isEnglish;

  @override
  Widget build(BuildContext context) {
    final steps = isEnglish
        ? const [
            'Find North with a map, another phone or an ordinary compass.',
            'Lay your phone flat with its top edge pointing North.',
            'The needle with the Kaaba now points to the Qibla.',
          ]
        : const [
            'Cari arah Utara dengan peta, HP lain, atau kompas biasa.',
            'Letakkan HP mendatar dengan sisi atas menghadap Utara.',
            'Jarum berlambang Kabah kini menunjuk ke arah kiblat.',
          ];
    final textStyle = TextStyle(
      color: SolatifyColors.text(context),
      fontSize: SolatifyType.body,
      height: 1.4,
    );

    return GlassContainer(
      borderRadius: SolatifyRadius.md,
      padding: SolatifySpacing.compactCard,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (index, step) in steps.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: SolatifySpacing.sm),
              child: MergeSemantics(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${index + 1}.',
                      style: textStyle.copyWith(
                        color: AppTheme.readableAccent(context),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(width: SolatifySpacing.xs),
                    Expanded(child: Text(step, style: textStyle)),
                  ],
                ),
              ),
            ),
          Text(
            isEnglish
                ? 'An ordinary compass shows magnetic north. In some countries '
                      'that is more than 10° away from the true north used '
                      'here.'
                : 'Kompas biasa menunjuk utara magnetis. Di sebagian negara '
                      'selisihnya lebih dari 10° dari utara sebenarnya yang '
                      'dipakai di sini.',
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
