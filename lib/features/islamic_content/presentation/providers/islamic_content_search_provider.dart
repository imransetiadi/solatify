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

/// One search hit, with all of its text. The Indonesian text is the original;
/// the English fields may be empty where there is no translation.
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
    this.arabicText = '',
    this.latinText = '',
    this.meaning = '',
    this.meaningEn = '',
    this.note = '',
    this.noteEn = '',
    this.source = '',
    this.sourceEn = '',
    this.count = 1,
    this.isPage = false,
    this.keywords = const [],
    this.keywordsEn = const [],
  });

  final String category;
  final String title;

  /// The meaning of the Arabic, or the text itself where there is none.
  final String subtitle;

  /// The page that lists all items of this kind.
  final String route;
  final IconData icon;
  final String categoryEn;
  final String titleEn;
  final String subtitleEn;
  final String arabicText;
  final String latinText;

  /// Only for prayer steps, whose [subtitle] says what to do.
  final String meaning;
  final String meaningEn;
  final String note;
  final String noteEn;
  final String source;
  final String sourceEn;

  /// How many times to recite it.
  final int count;

  /// Whether this is a page and not a text: a tap opens it at once.
  final bool isPage;

  /// Text that is searched but not shown.
  final List<String> keywords;
  final List<String> keywordsEn;

  static String _pick(bool english, String en, String id) =>
      english && en.isNotEmpty ? en : id;

  String categoryFor({required bool english}) =>
      _pick(english, categoryEn, category);
  String titleFor({required bool english}) => _pick(english, titleEn, title);
  String subtitleFor({required bool english}) =>
      _pick(english, subtitleEn, subtitle);
  String meaningFor({required bool english}) =>
      _pick(english, meaningEn, meaning);
  String noteFor({required bool english}) => _pick(english, noteEn, note);
  String sourceFor({required bool english}) => _pick(english, sourceEn, source);

  late final SearchText _title = SearchText('$category $title');
  late final SearchText _titleEn = SearchText('$categoryEn $titleEn');
  late final SearchText _all = SearchText(
    [
      category,
      title,
      subtitle,
      latinText,
      arabicText,
      meaning,
      note,
      source,
      ...keywords,
    ].join(' '),
  );
  late final SearchText _allEn = SearchText(
    [
      categoryEn,
      titleEn,
      subtitleEn,
      latinText,
      arabicText,
      meaningEn,
      noteEn,
      sourceEn,
      ...keywordsEn,
    ].join(' '),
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
            arabicText: dua.arabicText,
            latinText: dua.latinText,
            source: dua.source,
            sourceEn: en.trSource(dua.source),
            keywords: [dua.category],
            keywordsEn: [en.tr(dua.category)],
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
            arabicText: dhikr.arabicText,
            latinText: dhikr.latinText,
            note: dhikr.note,
            noteEn: dhikr.noteFor(english: true),
            count: dhikr.count,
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
            arabicText: dhikr.arabicText,
            latinText: dhikr.latinText,
            note: dhikr.note,
            noteEn: dhikr.noteFor(english: true),
            count: dhikr.count,
          ),
        IslamicContentSearchItem(
          category: 'Dzikir',
          categoryEn: 'Dhikr',
          title: 'Hitung dzikir setelah salat',
          titleEn: 'Count the dhikr after the prayer',
          subtitle: 'Istighfar, tasbih, tahmid, dan takbir',
          subtitleEn: 'Istighfar, tasbih, tahmid and takbir',
          route: AppRoutes.dhikrAfterPrayer,
          isPage: true,
          icon: Icons.mosque_outlined,
          keywords: ['wirid', 'usai', 'sesudah', 'penghitung'],
          keywordsEn: ['counter', 'tasbeeh', 'subha', 'salah', 'salat'],
        ),
        IslamicContentSearchItem(
          category: 'Dzikir',
          categoryEn: 'Dhikr',
          title: 'Penghitung dzikir',
          titleEn: 'Dhikr counter',
          subtitle: 'Tasbih digital untuk dzikir apa pun',
          subtitleEn: 'A digital tasbih for any dhikr',
          route: AppRoutes.dhikrTally,
          isPage: true,
          icon: Icons.touch_app_outlined,
          keywords: ['hitung', 'menghitung', 'counter'],
          keywordsEn: ['count', 'tasbeeh', 'misbaha', 'beads'],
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
            arabicText: name.arabicName,
            note: name.description,
            noteEn: name.descriptionFor(english: true),
            keywordsEn: ['names of Allah'],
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
            source: tip.reference,
            sourceEn: en.trSource(tip.reference),
            keywords: [tip.category],
            keywordsEn: [en.tr(tip.category)],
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
            arabicText: step.arabicText,
            latinText: step.latinText,
            meaning: step.meaning,
            meaningEn: en.guide(step.meaning),
            note: step.note,
            noteEn: en.guide(step.note),
            keywordsEn: ['salah', 'salat'],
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
            arabicText: dhikr.arabicText,
            latinText: dhikr.latinText,
            count: dhikr.count,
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
