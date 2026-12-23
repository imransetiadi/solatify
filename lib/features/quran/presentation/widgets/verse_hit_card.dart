import 'package:flutter/material.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/localization/islamic_content_localizer.dart';
import 'package:solatify/core/theme/arabic_font.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/core/widgets/glass_container.dart';
import 'package:solatify/core/widgets/responsive_layout.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/features/quran/domain/verse_search.dart';

/// A verse that was found, with the words that were looked for.
class VerseHitCard extends StatelessWidget {
  const VerseHitCard({
    super.key,
    required this.hit,
    required this.surahName,
    required this.query,
    required this.onTap,
  });

  final VerseText hit;
  final String surahName;
  final String query;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final accent = AppTheme.readableAccent(context);
    final place = l.verseSource(surahName, hit.verse);

    return Padding(
      padding: const EdgeInsets.only(bottom: SolatifySpacing.sm),
      child: GlassContainer(
        opacity: 0.92,
        borderRadius: SolatifyRadius.md,
        padding: ResponsiveLayout.listCardPadding,
        semanticLabel: [
          l.verseOf(surahName, hit.verse),
          l.isEnglish ? hit.arabic : hit.translation,
        ].join('. '),
        onTap: onTap,
        child: ExcludeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                place,
                style: TextStyle(
                  color: accent,
                  fontSize: SolatifyType.caption,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: SolatifySpacing.xs),
              VerseExcerpt(verse: hit, query: query),
            ],
          ),
        ),
      ),
    );
  }
}

/// The beginning of a verse, or the part of it with the words of [query]: the
/// translation, and the Arabic when there is none in the language of the app
/// or when [query] is Arabic.
class VerseExcerpt extends StatelessWidget {
  const VerseExcerpt({super.key, required this.verse, this.query = ''});

  final VerseText verse;
  final String query;

  /// Text before the first word found, so that this word is in view.
  static const int _lead = 60;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final accent = AppTheme.readableAccent(context);
    final showArabic = l.isEnglish || VerseSearch.isArabic(query);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showArabic) ...[
          Text(
            verse.arabic,
            textDirection: TextDirection.rtl,
            locale: const Locale('ar'),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: arabicFontFamily,
              color: SolatifyColors.text(context),
              fontSize: 20,
              height: 1.9,
            ),
          ),
          // Room for the marks below the last line.
          const SizedBox(height: SolatifySpacing.sm),
        ],
        if (!l.isEnglish)
          Text.rich(
            _translation(accent),
            maxLines: showArabic ? 2 : 4,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: showArabic
                  ? SolatifyColors.muted(context)
                  : SolatifyColors.text(context),
              fontSize: SolatifyType.body,
              height: 1.45,
            ),
          ),
      ],
    );
  }

  TextSpan _translation(Color accent) {
    final text = verse.translation;
    if (query.isEmpty ||
        VerseSearch.isArabic(query) ||
        VerseSearch.isName(query)) {
      return TextSpan(text: text);
    }

    final toFind = VerseSearch.wordsToFind(query);
    final found = [
      for (final word in RegExp(
        r"[\p{L}\p{N}'’]+",
        unicode: true,
      ).allMatches(text))
        if (VerseSearch.isFoundBy(word[0]!, toFind)) word,
    ];
    var end = 0;
    if (found.isNotEmpty && found.first.start > _lead) {
      end = text.indexOf(' ', found.first.start - _lead) + 1;
    }
    final spans = <TextSpan>[if (end > 0) const TextSpan(text: '… ')];
    for (final word in found) {
      spans
        ..add(TextSpan(text: text.substring(end, word.start)))
        ..add(
          TextSpan(
            text: word[0],
            style: TextStyle(color: accent, fontWeight: FontWeight.w800),
          ),
        );
      end = word.end;
    }
    spans.add(TextSpan(text: text.substring(end)));
    return TextSpan(children: spans);
  }
}
