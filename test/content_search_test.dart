import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/core/utils/search_text.dart';
import 'package:solatify/features/islamic_content/presentation/providers/islamic_content_search_provider.dart';
import 'package:solatify/features/islamic_content/presentation/screens/islamic_content_screen.dart';

bool _finds(String query, String text) =>
    SearchText(text).matches(SearchText(query));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('spelling', () {
    const same = [
      ['salat', 'shalat', 'sholat', 'solat'],
      ['dzikir', 'zikir', 'dhikr', 'dzikr'],
      ['wudu', 'wudhu', 'wudlu'],
      ['ramadan', 'ramadhan', 'romadhon'],
      ['duha', 'dhuha', 'dluha'],
      ['kahf', 'kahfi'],
      ['shalawat', 'salawat', 'sholawat', 'selawat'],
      ['sunnah', 'sunah'],
      ['tahajud', 'tahajjud'],
      ['rezeki', 'rizki', 'rejeki'],
      ["Qur'an", 'Qur’an', 'quran'],
      ['hadis', 'hadits'],
      ['maghrib', 'magrib'],
      ['Ar-Rahman', 'ar rahman', 'arrahman'],
      ['Al-Fatihah', 'alfatihah', 'al fatihah'],
    ];
    for (final spellings in same) {
      test(spellings.join(' = '), () {
        for (final query in spellings) {
          for (final text in spellings) {
            // Two words typed for a name stored as one is not supported.
            if (query.contains(RegExp('[ -]')) &&
                !text.contains(RegExp('[ -]'))) {
              continue;
            }
            expect(
              _finds(query, 'a $text b'),
              isTrue,
              reason: '"$query" should find "$text"',
            );
          }
        }
      });
    }

    test('folding does not bring up unrelated words', () {
      expect(_finds('isya', 'tidak bisa'), isFalse);
      expect(_finds('ashar', 'pahala besar'), isFalse);
      expect(_finds('solat', 'solusi'), isFalse);
      expect(_finds('sholat', 'berbuat salah'), isFalse);
      expect(_finds('doa', 'salat dua rakaat'), isFalse);
    });

    test('every word has to occur; no words finds nothing', () {
      expect(_finds('doa tidur', 'Doa Sebelum Tidur'), isTrue);
      expect(_finds('doa makan', 'Doa Sebelum Tidur'), isFalse);
      expect(_finds(' - ', 'Doa'), isFalse);
    });

    test('Arabic is found without vowel marks and with any alef', () {
      expect(_finds('الرحمن', 'الرَّحْمَٰنُ'), isTrue);
      expect(_finds('اعوذ', 'أَعُوذُ بِاللَّهِ'), isTrue);
    });
  });

  group('content', () {
    late List<IslamicContentSearchItem> items;

    setUpAll(() async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      items = await container.read(islamicContentSearchIndexProvider.future);
    });

    test('English words find content in English', () {
      for (final query in [
        'prayer',
        'salah',
        'salat',
        'dhikr',
        'dua',
        'sleep',
        'travel',
        'forgiveness',
        'parents',
        'rain',
        'eating',
        'wudu',
        'most merciful',
        'qunut',
        'duha',
      ]) {
        expect(
          searchIslamicContentItems(items, query, english: true),
          isNotEmpty,
          reason: query,
        );
      }
    });

    test('Indonesian words in any spelling find content', () {
      int count(String query) => searchIslamicContentItems(items, query).length;
      expect(count('salat'), greaterThan(10));
      expect(count('shalat'), greaterThanOrEqualTo(count('salat')));
      expect(count('sholat'), greaterThanOrEqualTo(count('salat')));
      for (final query in ['wudu', 'zikir', 'duha', 'rizki', 'arrahman']) {
        expect(count(query), greaterThan(0), reason: query);
      }
    });

    test('the other language is only searched when nothing is found', () {
      // "puasa" is no English word, but is still found.
      expect(
        searchIslamicContentItems(items, 'puasa', english: true),
        isNotEmpty,
      );
      // "hair" and "fair" in the English text must not answer "air" (water).
      for (final item in searchIslamicContentItems(items, 'air')) {
        expect(
          item.matches(SearchText('air'), english: false),
          isTrue,
          reason: item.title,
        );
      }
    });

    test('hits in the title come first', () {
      final results = searchIslamicContentItems(items, 'tidur');
      final inTitle = [
        for (final item in results) item.title.toLowerCase().contains('tidur'),
      ];
      expect(inTitle.first, isTrue);
      expect(inTitle, [...inTitle]..sort((a, b) => a == b ? 0 : (a ? -1 : 1)));
    });

    test('every item has English text to show', () {
      for (final item in items) {
        expect(item.categoryEn, isNotEmpty, reason: item.title);
        expect(item.titleEn, isNotEmpty, reason: item.title);
        expect(item.subtitleEn, isNotEmpty, reason: item.title);
      }
    });
  });

  testWidgets('results are shown in English when the app is', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const IslamicContentScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'sleep');
    await tester.pumpAndSettle();

    expect(find.text('DAILY DUAS'), findsWidgets);
    expect(find.textContaining('Tidur'), findsNothing);
    expect(find.textContaining('No matching content'), findsNothing);
  });
}
