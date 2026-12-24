import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/theme/arabic_text_size.dart';
import 'package:solatify/core/widgets/arabic_size_slider.dart';
import 'package:solatify/core/widgets/responsive_layout.dart';
import 'package:solatify/core/widgets/sheet_name.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';

Future<void> showArabicTextSizeSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _ArabicTextSizeSheet(),
    );

class _ArabicTextSizeSheet extends ConsumerWidget {
  const _ArabicTextSizeSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return SheetName(
      name: l.arabicTextSize,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, SolatifySpacing.xl),
          child: ResponsiveCenter(
            maxWidth: 560,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    l.arabicTextSize,
                    style: TextStyle(
                      color: SolatifyColors.text(context),
                      fontSize: SolatifyType.pageTitle,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l.arabicTextSizeNote,
                  style: TextStyle(
                    color: SolatifyColors.muted(context),
                    fontSize: SolatifyType.caption,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: SolatifySpacing.lg),
                ArabicSizeSlider(
                  size: ref.watch(arabicTextSizeProvider),
                  min: arabicTextMinSize,
                  max: arabicTextMaxSize,
                  onChanged: ref.read(arabicTextSizeProvider.notifier).set,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
