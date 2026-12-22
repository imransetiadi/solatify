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

/// The real-world direction the top of the phone is pointed at when the phone
/// has no compass of its own.
enum QiblaReference { north, sun }

/// Says that the phone has no usable compass. Kept to one low row so the dial
/// stays in view on small phones, which are the ones without the sensor.
class QiblaNoCompassNotice extends StatelessWidget {
  const QiblaNoCompassNotice({
    super.key,
    required this.canUseSun,
    required this.isEnglish,
  });

  final bool canUseSun;
  final bool isEnglish;

  @override
  Widget build(BuildContext context) {
    final way = switch ((isEnglish, canUseSun)) {
      (true, true) => 'You can still find the Qibla with the sun.',
      (true, false) => 'You can still find the Qibla from North.',
      (false, true) => 'Kiblat tetap bisa dicari dengan matahari.',
      (false, false) => 'Kiblat tetap bisa dicari dari arah Utara.',
    };
    return GlassContainer(
      borderRadius: SolatifyRadius.md,
      padding: SolatifySpacing.compactCard,
      child: MergeSemantics(
        child: Row(
          children: [
            Container(
              width: SolatifyIconSize.cardBox,
              height: SolatifyIconSize.cardBox,
              decoration: BoxDecoration(
                color: SolatifyColors.accentSoft(context),
                borderRadius: SolatifyRadius.icon,
              ),
              child: Icon(
                Icons.explore_off_outlined,
                color: AppTheme.readableAccent(context),
                size: SolatifyIconSize.cardIcon,
              ),
            ),
            const SizedBox(width: SolatifySpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isEnglish
                        ? 'Compass not available'
                        : 'Sensor kompas tidak tersedia',
                    style: TextStyle(
                      color: SolatifyColors.text(context),
                      fontWeight: FontWeight.bold,
                      fontSize: SolatifyType.cardTitle,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    way,
                    style: TextStyle(
                      color: SolatifyColors.muted(context),
                      fontWeight: FontWeight.w600,
                      fontSize: SolatifyType.caption,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lets the person choose what to point the phone at.
class QiblaReferenceSwitch extends StatelessWidget {
  const QiblaReferenceSwitch({
    super.key,
    required this.selected,
    required this.onChanged,
    required this.isEnglish,
  });

  final QiblaReference selected;
  final ValueChanged<QiblaReference> onChanged;
  final bool isEnglish;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<QiblaReference>(
      showSelectedIcon: false,
      style: const ButtonStyle(
        minimumSize: WidgetStatePropertyAll(Size(0, SolatifyTapTarget.min)),
      ),
      segments: [
        ButtonSegment(
          value: QiblaReference.sun,
          icon: const Icon(Icons.wb_sunny_outlined),
          label: Text(isEnglish ? 'Sun' : 'Matahari'),
        ),
        ButtonSegment(
          value: QiblaReference.north,
          icon: const Icon(Icons.explore_outlined),
          label: Text(isEnglish ? 'North' : 'Utara'),
        ),
      ],
      selected: {selected},
      onSelectionChanged: (selection) => onChanged(selection.first),
    );
  }
}

/// Says which real-world direction the top of the phone has to point to for
/// the fixed dial below it to be right.
class QiblaReferenceLabel extends StatelessWidget {
  const QiblaReferenceLabel({
    super.key,
    required this.reference,
    required this.isEnglish,
  });

  final QiblaReference reference;
  final bool isEnglish;

  @override
  Widget build(BuildContext context) {
    final text = switch (reference) {
      QiblaReference.north =>
        isEnglish
            ? 'Point the top of the phone North'
            : 'Arahkan sisi atas HP ke Utara',
      QiblaReference.sun =>
        isEnglish
            ? 'Point the top of the phone at the sun'
            : 'Arahkan sisi atas HP ke matahari',
    };
    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.arrow_upward_rounded,
            color: AppTheme.readableAccent(context),
            size: SolatifyIconSize.cardIcon,
          ),
          const SizedBox(width: SolatifySpacing.xs),
          Flexible(
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: SolatifyColors.text(context),
                fontWeight: FontWeight.w800,
                fontSize: SolatifyType.cardTitle,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// How to find the Qibla with the fixed dial on a phone without a compass.
class QiblaWithoutCompassSteps extends StatelessWidget {
  const QiblaWithoutCompassSteps({
    super.key,
    required this.reference,
    required this.isEnglish,
  });

  final QiblaReference reference;
  final bool isEnglish;

  List<String> get _steps => switch (reference) {
    QiblaReference.north =>
      isEnglish
          ? const [
              'Find North with a map, another phone or an ordinary compass.',
              'Lay your phone flat with its top edge pointing North.',
              'The needle with the Kaaba now points to the Qibla.',
            ]
          : const [
              'Cari arah Utara dengan peta, HP lain, atau kompas biasa.',
              'Letakkan HP mendatar dengan sisi atas menghadap Utara.',
              'Jarum berlambang Kabah kini menunjuk ke arah kiblat.',
            ],
    QiblaReference.sun =>
      isEnglish
          ? const [
              'Lay your phone flat in direct sunlight and stand a pen upright '
                  'at the middle of its top edge.',
              'Turn the phone until the pen\'s shadow falls straight down to '
                  'the bottom edge.',
              'The needle with the Kaaba now points to the Qibla.',
            ]
          : const [
              'Letakkan HP mendatar di bawah sinar matahari, lalu tegakkan '
                  'pulpen di tengah tepi atasnya.',
              'Putar HP sampai bayangan pulpen jatuh lurus ke tepi bawah HP.',
              'Jarum berlambang Kabah kini menunjuk ke arah kiblat.',
            ],
  };

  String get _note => switch (reference) {
    QiblaReference.north =>
      isEnglish
          ? 'An ordinary compass shows magnetic north. In some countries that '
                'is more than 10° away from the true north used here.'
          : 'Kompas biasa menunjuk utara magnetis. Di sebagian negara '
                'selisihnya lebih dari 10° dari utara sebenarnya yang dipakai '
                'di sini.',
    QiblaReference.sun =>
      isEnglish
          ? 'Do not look straight at the sun. This only works if the location '
                'above and the clock of your phone are right.'
          : 'Jangan menatap matahari langsung. Cara ini hanya tepat jika '
                'lokasi di atas dan jam HP sudah benar.',
  };

  @override
  Widget build(BuildContext context) {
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
          for (final (index, step) in _steps.indexed)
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
            _note,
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
