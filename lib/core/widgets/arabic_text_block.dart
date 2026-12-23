import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/theme/arabic_font.dart';
import 'package:solatify/core/theme/arabic_text_size.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';

/// The Arabic of a dua or dhikr in its tinted box, in the size the user
/// chose in Settings.
class ArabicTextBlock extends ConsumerWidget {
  const ArabicTextBlock(this.text, {super.key});

  final String text;

  /// A pause mark of the Qur'an (U+06D6 to U+06DC) is written after a space.
  /// Drawn as it is, a line could end at that space and the mark would hang
  /// at the start of the next line, away from its word.
  static String _keepPauseMarks(String text) =>
      text.replaceAllMapped(RegExp(' (?=[\u06d6-\u06dc])'), (_) => '\u00a0');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final size = ref.watch(arabicTextSizeProvider);
    final drawnSize = MediaQuery.textScalerOf(context).scale(size);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        14,
        14,
        14,
        math.max(14, roomBelowArabic(drawnSize)),
      ),
      decoration: BoxDecoration(
        color: SolatifyColors.accentSoft(context),
        borderRadius: SolatifyRadius.compactCard,
        border: Border.all(color: SolatifyColors.border(context)),
      ),
      child: Text(
        _keepPauseMarks(text),
        textAlign: TextAlign.right,
        textDirection: TextDirection.rtl,
        locale: const Locale('ar'),
        style: TextStyle(
          fontFamily: arabicFontFamily,
          fontSize: size,
          height: 2,
          color: SolatifyColors.text(context),
        ),
      ),
    );
  }
}
