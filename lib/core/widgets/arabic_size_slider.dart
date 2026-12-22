import 'package:flutter/material.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/theme/arabic_font.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';

/// Slider for the size of Arabic text, with the Basmalah in that size
/// below it.
class ArabicSizeSlider extends StatelessWidget {
  const ArabicSizeSlider({
    super.key,
    required this.size,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final double size;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final textColor = SolatifyColors.text(context);
    final textScaler = MediaQuery.textScalerOf(context);
    final largest = textScaler.scale(max);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l.arabicSize,
                style: TextStyle(color: textColor, fontWeight: FontWeight.w700),
              ),
            ),
            Text(
              size.round().toString(),
              style: TextStyle(color: SolatifyColors.muted(context)),
            ),
          ],
        ),
        Slider(
          value: size,
          min: min,
          max: max,
          divisions: (max - min) ~/ 2,
          label: size.round().toString(),
          semanticFormatterCallback: (value) =>
              '${l.arabicSize} ${value.round()}',
          onChanged: (value) {
            if (value.round() != size.round()) SolatifyHaptics.selection();
            onChanged(value);
          },
        ),
        ExcludeSemantics(
          child: Container(
            // As tall as the largest size needs, so the slider stays under the
            // finger instead of moving as the text grows.
            constraints: BoxConstraints(
              minHeight: largest * 2 + roomBelowArabic(largest),
            ),
            alignment: Alignment.center,
            padding: EdgeInsets.fromLTRB(
              SolatifySpacing.md,
              0,
              SolatifySpacing.md,
              roomBelowArabic(textScaler.scale(size)),
            ),
            decoration: BoxDecoration(
              color: SolatifyColors.raisedSurface(context),
              borderRadius: SolatifyRadius.icon,
            ),
            child: Text(
              'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.center,
              locale: const Locale('ar'),
              style: TextStyle(
                fontFamily: arabicFontFamily,
                color: textColor,
                fontSize: size,
                height: 2,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
