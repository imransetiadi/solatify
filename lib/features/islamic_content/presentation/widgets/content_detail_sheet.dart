import 'package:flutter/material.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/localization/islamic_content_localizer.dart';
import 'package:solatify/core/theme/arabic_font.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/core/widgets/share_text_button.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/features/islamic_content/presentation/providers/islamic_content_search_provider.dart';

/// Shows the whole of a search hit over the results, so the reader neither
/// has to find it again in its list nor loses the search.
Future<void> showContentDetailSheet(
  BuildContext context, {
  required IslamicContentSearchItem item,
  required VoidCallback onOpenList,
}) {
  FocusManager.instance.primaryFocus?.unfocus();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheetContext) => _ContentDetailSheet(
      item: item,
      onOpenList: () {
        Navigator.of(sheetContext).pop();
        onOpenList();
      },
    ),
  );
}

class _ContentDetailSheet extends StatelessWidget {
  const _ContentDetailSheet({required this.item, required this.onOpenList});

  final IslamicContentSearchItem item;
  final VoidCallback onOpenList;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final english = l.isEnglish;
    final accent = AppTheme.readableAccent(context);
    final muted = SolatifyColors.muted(context);
    final body = TextStyle(
      color: SolatifyColors.text(context),
      fontSize: SolatifyType.body,
      height: 1.6,
    );
    final category = item.categoryFor(english: english);
    final meaning = item.meaningFor(english: english);
    final note = item.noteFor(english: english);
    final source = item.sourceFor(english: english);

    // Summaries of the prayer guide are lists joined with bullets.
    final parts = item.subtitleFor(english: english).split(' • ');
    final lines = [
      for (final part in parts) parts.length > 1 ? '•  $part' : part,
    ];
    final subtitle = [for (final line in lines) Text(line, style: body)];

    final sections = <List<Widget>>[
      // What to do in a prayer step comes before what to recite.
      if (meaning.isNotEmpty) subtitle,
      if (item.arabicText.isNotEmpty) [_ArabicBlock(text: item.arabicText)],
      if (item.latinText.isNotEmpty)
        [
          Text(
            item.latinText,
            style: body.copyWith(color: muted, fontStyle: FontStyle.italic),
          ),
        ],
      if (meaning.isNotEmpty) [Text(meaning, style: body)] else subtitle,
      if (note.isNotEmpty) [Text(note, style: body.copyWith(color: muted))],
      if (source.isNotEmpty)
        [
          Text(
            l.sourceIs(source),
            style: TextStyle(
              color: muted,
              fontSize: SolatifyType.caption,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: SolatifySpacing.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  category.toUpperCase(),
                  style: TextStyle(
                    color: accent,
                    fontWeight: FontWeight.w700,
                    fontSize: SolatifyType.eyebrow,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: SolatifySpacing.xs),
                Semantics(
                  header: true,
                  child: Text(
                    item.titleFor(english: english),
                    style: TextStyle(
                      color: SolatifyColors.text(context),
                      fontWeight: FontWeight.w800,
                      fontSize: SolatifyType.sectionTitle,
                      height: 1.25,
                    ),
                  ),
                ),
                if (item.count > 1) ...[
                  const SizedBox(height: SolatifySpacing.xs),
                  Text(
                    l.readCount(item.count),
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.bold,
                      fontSize: SolatifyType.caption,
                    ),
                  ),
                ],
                for (final section in sections) ...[
                  const SizedBox(height: SolatifySpacing.md),
                  ...section,
                ],
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            SolatifySpacing.xl,
            SolatifySpacing.md,
            SolatifySpacing.xl,
            SolatifySpacing.lg,
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(SolatifyTapTarget.min),
                  ),
                  onPressed: onOpenList,
                  icon: Icon(item.icon, size: SolatifyIconSize.inline),
                  label: Text(
                    english ? 'See all: $category' : 'Lihat semua: $category',
                  ),
                ),
              ),
              const SizedBox(width: SolatifySpacing.xs),
              // The same, in the same order.
              ShareTextButton(
                tooltip: l.share,
                color: accent,
                text: [
                  item.titleFor(english: english),
                  if (item.count > 1) l.readCount(item.count),
                  if (meaning.isNotEmpty) lines.join('\n'),
                  item.arabicText,
                  item.latinText,
                  if (meaning.isNotEmpty) meaning else lines.join('\n'),
                  note,
                  if (source.isNotEmpty) l.sourceIs(source),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ArabicBlock extends StatelessWidget {
  const _ArabicBlock({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(SolatifySpacing.md),
      decoration: BoxDecoration(
        color: SolatifyColors.accentSoft(context),
        borderRadius: SolatifyRadius.compactCard,
        border: Border.all(color: SolatifyColors.border(context)),
      ),
      child: Text(
        text,
        textAlign: TextAlign.right,
        textDirection: TextDirection.rtl,
        style: TextStyle(
          fontFamily: arabicFontFamily,
          fontSize: 24,
          height: 2,
          color: SolatifyColors.text(context),
        ),
      ),
    );
  }
}
