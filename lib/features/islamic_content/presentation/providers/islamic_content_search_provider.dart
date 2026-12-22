import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/localization/islamic_content_localizer.dart';
import 'package:solatify/core/navigation/app_routes.dart';
import 'package:solatify/core/utils/search_text.dart';
import 'package:solatify/features/asmaul_husna/presentation/providers/asmaul_husna_provider.dart';
import 'package:solatify/features/dhikr/presentation/providers/dhikr_provider.dart';
import 'package:solatify/features/duas/presentation/providers/duas_provider.dart';
import 'package:solatify/features/islamic_tips/presentation/providers/tips_provider.dart';
import 'package:solatify/features/prayer_guide/presentation/prayer_guide_english.dart';
import 'package:solatify/features/prayer_guide/presentation/providers/prayer_guide_provider.dart';

/// One search hit. The Indonesian text is the original; the English fields
/// may be empty where there is no translation.
class IslamicContentSearchItem {
  IslamicContentSearchItem({
    required this.category,
    required this.title,
    required this.subtitle,
    required this.route,
    required this.icon,
    this.categoryEn = '',
    this.titleEn = '',
    this.subtitleEn = '',
    this.keywords = const [],
    this.keywordsEn = const [],
  });

  final String category;
  final String title;
  final String subtitle;
  final String route;
  final IconData icon;
  final String categoryEn;
  final String titleEn;
  final String subtitleEn;

  /// Text that is searched but not shown, such as transliteration.
  final List<String> keywords;
  final List<String> keywordsEn;

  String categoryFor({required bool english}) =>
      english && categoryEn.isNotEmpty ? categoryEn : category;
  String titleFor({required bool english}) =>
      english && titleEn.isNotEmpty ? titleEn : title;
  String subtitleFor({required bool english}) =>
      english && subtitleEn.isNotEmpty ? subtitleEn : subtitle;

  late final SearchText _title = SearchText('$category $title');
  late final SearchText _titleEn = SearchText('$categoryEn $titleEn');
  late final SearchText _all = SearchText(
    [category, title, subtitle, ...keywords].join(' '),
  );
  late final SearchText _allEn = SearchText(
    [categoryEn, titleEn, subtitleEn, ...keywordsEn].join(' '),
  );

  bool matches(SearchText query, {required bool english}) =>
      (english ? _allEn : _all).matches(query);

  bool titleMatches(SearchText query, {required bool english}) =>
      (english ? _titleEn : _title).matches(query);
}

final islamicContentSearchQueryProvider = StateProvider<String>((ref) => '');

final islamicContentSearchIndexProvider =
    FutureProvider<List<IslamicContentSearchItem>>((ref) async {
      final duas = await ref.watch(duasProvider.future);
      final tips = await ref.watch(tipsProvider.future);
      final asmaulHusna = await ref.watch(asmaulHusnaProvider.future);
      final morningDhikr = ref.watch(morningDhikrProvider);
      final eveningDhikr = ref.watch(eveningDhikrProvider);
      final prayerSummaries = ref.watch(prayerGuideSummariesProvider);
      final prayerSteps = ref.watch(prayerGuideStepsProvider);
      final postPrayerDhikr = ref.watch(postPrayerDhikrProvider);

      const en = AppLocalizations(Locale('en'));

      final items = <IslamicContentSearchItem>[
        for (final dua in duas)
          IslamicContentSearchItem(
            category: 'Doa Harian',
            categoryEn: 'Daily Duas',
            title: dua.title,
            titleEn: en.tr(dua.title),
            subtitle: dua.meaning,
            subtitleEn: en.tr(dua.meaning),
            route: AppRoutes.duas,
            icon: Icons.volunteer_activism_outlined,
            keywords: [dua.category, dua.latinText, dua.arabicText, dua.source],
            keywordsEn: [
              en.tr(dua.category),
              dua.latinText,
              dua.arabicText,
              en.trSource(dua.source),
            ],
          ),
        for (final dhikr in morningDhikr)
          IslamicContentSearchItem(
            category: 'Dzikir Pagi',
            categoryEn: 'Morning Dhikr',
            title: dhikr.title,
            titleEn: dhikr.titleFor(english: true),
            subtitle: dhikr.meaning,
            subtitleEn: dhikr.meaningFor(english: true),
            route: AppRoutes.dhikr,
            icon: Icons.wb_twilight_outlined,
            keywords: [dhikr.latinText, dhikr.arabicText, dhikr.note],
            keywordsEn: [
              dhikr.latinText,
              dhikr.arabicText,
              dhikr.noteFor(english: true),
            ],
          ),
        for (final dhikr in eveningDhikr)
          IslamicContentSearchItem(
            category: 'Dzikir Petang',
            categoryEn: 'Evening Dhikr',
            title: dhikr.title,
            titleEn: dhikr.titleFor(english: true),
            subtitle: dhikr.meaning,
            subtitleEn: dhikr.meaningFor(english: true),
            route: AppRoutes.dhikr,
            icon: Icons.nightlight_round,
            keywords: [dhikr.latinText, dhikr.arabicText, dhikr.note],
            keywordsEn: [
              dhikr.latinText,
              dhikr.arabicText,
              dhikr.noteFor(english: true),
            ],
          ),
        for (final name in asmaulHusna)
          IslamicContentSearchItem(
            category: 'Asmaul Husna',
            categoryEn: 'Asmaul Husna',
            title: name.latinName,
            titleEn: name.latinName,
            subtitle: name.meaning,
            subtitleEn: name.meaningFor(english: true),
            route: AppRoutes.asmaulHusna,
            icon: Icons.font_download_outlined,
            keywords: [name.arabicName, name.description],
            keywordsEn: [
              'names of Allah',
              name.arabicName,
              name.descriptionFor(english: true),
            ],
          ),
        for (final tip in tips)
          IslamicContentSearchItem(
            category: 'Tips Islami',
            categoryEn: 'Islamic Tips',
            title: tip.title,
            titleEn: en.tr(tip.title),
            subtitle: tip.content,
            subtitleEn: en.tr(tip.content),
            route: AppRoutes.islamicTips,
            icon: Icons.lightbulb_outline,
            keywords: [tip.category, tip.reference],
            keywordsEn: [en.tr(tip.category), en.trSource(tip.reference)],
          ),
        for (final summary in prayerSummaries)
          IslamicContentSearchItem(
            category: 'Tuntunan Salat',
            categoryEn: 'Prayer Guide',
            title: summary.title,
            titleEn: en.guide(summary.title),
            subtitle: summary.items.join(' • '),
            subtitleEn: summary.items.map(en.guide).join(' • '),
            route: AppRoutes.prayerGuide,
            icon: Icons.menu_book_outlined,
            keywords: ['panduan salat', 'tata cara salat'],
            keywordsEn: ['how to pray', 'salah', 'salat'],
          ),
        for (final step in prayerSteps)
          IslamicContentSearchItem(
            category: 'Tuntunan Salat',
            categoryEn: 'Prayer Guide',
            title: step.title,
            titleEn: en.guide(step.title),
            subtitle: step.description,
            subtitleEn: en.guide(step.description),
            route: AppRoutes.prayerGuide,
            icon: Icons.menu_book_outlined,
            keywords: [step.latinText, step.meaning, step.note],
            keywordsEn: [
              'salah',
              'salat',
              step.latinText,
              en.guide(step.meaning),
              en.guide(step.note),
            ],
          ),
        for (final dhikr in postPrayerDhikr)
          IslamicContentSearchItem(
            category: 'Dzikir Setelah Salat',
            categoryEn: 'After-Prayer Dhikr',
            title: dhikr.title,
            titleEn: en.guide(dhikr.title),
            subtitle: dhikr.meaning,
            subtitleEn: en.guide(dhikr.meaning),
            route: AppRoutes.prayerGuide,
            icon: Icons.menu_book_outlined,
            keywords: [dhikr.latinText],
            keywordsEn: [dhikr.latinText],
          ),
      ];

      return items;
    });

/// Hits for the current query; the argument is whether the app is in English.
final islamicContentSearchResultsProvider =
    Provider.family<AsyncValue<List<IslamicContentSearchItem>>, bool>((
      ref,
      english,
    ) {
      final query = ref.watch(islamicContentSearchQueryProvider);
      final index = ref.watch(islamicContentSearchIndexProvider);

      return index.whenData(
        (items) => searchIslamicContentItems(items, query, english: english),
      );
    });

/// Finds [items] in the app's language, hits in the title first. Only when
/// that finds nothing is the other language searched, so an English reader can
/// still type "puasa" without "air" (water) bringing up every "prayer".
List<IslamicContentSearchItem> searchIslamicContentItems(
  List<IslamicContentSearchItem> items,
  String query, {
  bool english = false,
}) {
  final text = SearchText(query);
  if (text.isEmpty) return const [];

  for (final language in [english, !english]) {
    final hits = [
      for (final item in items)
        if (item.matches(text, english: language)) item,
    ];
    if (hits.isEmpty) continue;
    bool inTitle(IslamicContentSearchItem item) =>
        item.titleMatches(text, english: language);
    return [...hits.where(inTitle), ...hits.where((item) => !inTitle(item))];
  }
  return const [];
}
