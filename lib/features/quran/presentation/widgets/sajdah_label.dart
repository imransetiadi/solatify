import 'package:flutter/material.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/theme/arabic_font.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';

/// Stands below a verse of prostration, where a printed copy has its sign.
/// A tap says where the mark is from.
class SajdahLabel extends StatelessWidget {
  const SajdahLabel({super.key});

  static const _sign = '\u06e9';

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Align(
      // The Arabic verse ends on the left.
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        style: TextButton.styleFrom(
          foregroundColor: AppTheme.readableAccent(context),
          minimumSize: const Size(0, SolatifyTapTarget.min),
          padding: const EdgeInsets.symmetric(horizontal: SolatifySpacing.xs),
        ),
        icon: const ExcludeSemantics(
          child: Text(
            _sign,
            locale: Locale('ar'),
            style: TextStyle(
              fontFamily: arabicFontFamily,
              fontSize: 22,
              height: 1.2,
            ),
          ),
        ),
        label: Text(
          l.sajdahVerse,
          style: const TextStyle(
            fontSize: SolatifyType.caption,
            fontWeight: FontWeight.w800,
          ),
        ),
        onPressed: () => showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            semanticLabel: l.sajdahVerse,
            title: Text(l.sajdahVerse),
            content: Text(l.sajdahVerseNote),
            scrollable: true,
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(l.close),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
