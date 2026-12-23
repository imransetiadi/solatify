import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/features/quran/data/bundled_quran.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';
import 'package:solatify/features/quran/domain/verse_search.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/quran/presentation/screens/quran_home_screen.dart';
import 'package:solatify/features/quran/presentation/verse_search_provider.dart';
import 'package:solatify/features/quran/presentation/widgets/verse_hit_card.dart';
import 'package:solatify/features/settings/data/datasources/settings_local_data_source.dart';
import 'package:solatify/features/settings/data/repositories/settings_repository_impl.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<Surah> surahs;
  late VerseSearch search;
  setUpAll(() async {
    surahs = await BundledQuran().surahList();
    search = await BundledQuran().verseSearch();
  });

  List<String> places(String query, {bool inTranslation = true}) => [
    for (final hit in search.find(query, inTranslation: inTranslation))
      '${hit.surah}:${hit.verse}',
  ];

  test('looks in every verse, in the order of the Quran', () {
    expect(search.verses, hasLength(6236));
    final hits = search.find('الله');
    expect(hits.length, greaterThan(1500));
    final order = [for (final hit in hits) hit.surah * 1000 + hit.verse];
    expect(order, [...order]..sort());
  });

  test('the Basmalah above a surah is not part of its first verse', () {
    final first = search.verses.firstWhere(
      (verse) => verse.surah == 112 && verse.verse == 1,
    );
    expect(first.arabic, isNot(contains('بِسْمِ')));
    expect(places('بسم الله الرحمن الرحيم'), ['1:1', '27:30']);
  });

  group('in the translation', () {
    test('several words need not be next to each other', () {
      expect(places('kesulitan ada kemudahan'), containsAll(['94:5', '94:6']));
      expect(places('puasa ramadan'), contains('2:185'));
    });

    test('a word is found with its prefix, not inside another word', () {
      expect(places('sabar'), containsAll(['2:45', '2:153', '3:200']));
      for (final hit in search.find('api')) {
        expect(
          hit.translation.toLowerCase(),
          matches(RegExp(r'\b(ber|per)?api')),
        );
      }
    });

    test('the common spellings of a word find the same verses', () {
      final hits = places('salat');
      expect(hits, contains('2:43'));
      for (final spelling in ['sholat', 'shalat', 'solat', 'Salat']) {
        expect(places(spelling), hits, reason: spelling);
      }
    });

    test('short words are not mistaken for others', () {
      expect(places('isa'), contains('3:45'));
      expect(places('isya'), isNot(contains('3:45')));
      expect(places('adab').length, lessThan(places('azab').length));
    });

    test('a verse known by its name', () {
      for (final name in ['ayat kursi', 'Ayat Al-Kursi', 'ayatul kursi']) {
        expect(places(name), ['2:255'], reason: name);
        expect(places(name, inTranslation: false), ['2:255'], reason: name);
      }
    });

    test('is left out when the reader does not see it', () {
      expect(places('sabar', inTranslation: false), isEmpty);
    });

    test('one or two letters are not looked for', () {
      expect(VerseSearch.canSearch('ab'), isFalse);
      expect(VerseSearch.canSearch('255'), isFalse);
      expect(VerseSearch.canSearch('api'), isTrue);
      expect(places('ab'), isEmpty);
    });
  });

  group('in the Arabic text, typed the everyday way', () {
    const hits = {
      'قل هو الله أحد': '112:1',
      'إن مع العسر يسرا': '94:6',
      'الحي القيوم': '2:255',
      'ولا يئوده حفظهما': '2:255',
      'يا أيها الذين آمنوا': '2:153',
      'فبأي آلاء ربكما تكذبان': '55:13',
      'وأقيموا الصلاة': '2:43',
      'التوراة': '3:3',
      'والليل إذا يغشى': '92:1',
      'والعصر': '103:1',
      'داود': '2:251',
      'إبراهيم': '2:124',
      'إسرائيل': '2:40',
      'السماوات': '2:33',
      'مسؤولا': '17:34',
      'الآخرة': '2:4',
      'شيئا': '2:48',
    };
    for (final MapEntry(key: words, value: place) in hits.entries) {
      test('$words finds $place', () => expect(places(words), contains(place)));
    }

    test('a repeated verse is found every time', () {
      expect(places('فبأي آلاء ربكما تكذبان'), hasLength(31));
      expect(places('يا أيها الذين آمنوا'), hasLength(89));
    });

    test('without hamza, or with all the marks, makes no difference', () {
      final amanu = places('يا أيها الذين آمنوا');
      expect(places('يا ايها الذين امنوا'), amanu);
      expect(places('يَـٰٓأَيُّهَا ٱلَّذِينَ ءَامَنُوا۟'), amanu);
      expect(places('ٱلرَّحْمَٰنِ'), places('الرحمن'));
    });

    test('words copied from a verse find that verse', () {
      for (final verse in search.verses.where((verse) => verse.verse == 7)) {
        final words = verse.arabic.split(' ').skip(1).take(3).join(' ');
        expect(search.find(words), contains(verse), reason: words);
      }
    });
  });

  group('on the Quran page', () {
    late List<String> opened;

    Future<void> pump(
      WidgetTester tester, {
      String language = 'id',
      double width = 390,
      double textScale = 1,
    }) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      opened = [];
      final router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => const QuranHomeScreen()),
          GoRoute(
            path: '/quran/surah/:id',
            builder: (_, state) {
              opened.add(state.uri.toString());
              return const SizedBox();
            },
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            surahListProvider.overrideWith((ref) => surahs),
            verseSearchProvider.overrideWith((ref) => search),
            settingsProvider.overrideWith(
              (ref) => _Settings(language: language),
            ),
          ],
          child: MaterialApp.router(
            locale: Locale(language),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> type(WidgetTester tester, String text) async {
      await tester.enterText(find.byType(TextField), text);
      await tester.pump();
      // Results wait for a pause in the typing.
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
    }

    testWidgets('a verse found opens at that verse', (tester) async {
      await pump(tester);
      await type(tester, 'ayat kursi');
      expect(find.text('Di isi ayat: 1 hasil'), findsOneWidget);
      expect(find.text(BundledQuran.attributionId), findsOneWidget);
      expect(
        find.textContaining(RegExp('^Allah, tidak ada Tuhan')),
        findsOneWidget,
        reason: 'from its beginning, "kursi" is only a name here',
      );
      await tester.tap(find.text('QS. Al-Baqarah: 255'));
      await tester.pumpAndSettle();
      expect(opened, ['/quran/surah/2?scroll_to=255']);
    });

    testWidgets('a verse asked for by its place is the only card', (
      tester,
    ) async {
      await pump(tester);
      for (final text in ['2:255', 'QS. Al-Baqarah [2]: 255']) {
        await type(tester, text);
        expect(find.byType(VerseHitCard), findsOneWidget, reason: text);
        expect(find.text('Pindah ke ayat'), findsOneWidget, reason: text);
        expect(find.text('Al-Baqarah'), findsNothing, reason: text);
        expect(find.text(BundledQuran.attributionId), findsOneWidget);
      }
      await tester.tap(find.text('QS. Al-Baqarah: 255'));
      await tester.pumpAndSettle();
      expect(opened, ['/quran/surah/2?scroll_to=255']);
    });

    testWidgets('no word stands out in a verse asked for by its place', (
      tester,
    ) async {
      await pump(tester);
      // "ayat" is also a word of this verse.
      await type(tester, 'al jatsiyah ayat 6');
      expect(
        find.descendant(
          of: find.byType(VerseHitCard),
          matching: find.textContaining('Itulah ayat-ayat Allah'),
        ),
        findsOneWidget,
      );
      tester
          .widget<Text>(find.textContaining('Itulah ayat-ayat Allah'))
          .textSpan!
          .visitChildren((span) {
            expect(span.style?.fontWeight, isNot(FontWeight.w800));
            return true;
          });
    });

    testWidgets('a verse that the surah does not have', (tester) async {
      await pump(tester);
      await type(tester, '2:300');
      expect(find.text('Surah Al-Baqarah punya 286 ayat'), findsOneWidget);
      expect(find.text('Tidak ada ayat 300 di dalamnya.'), findsOneWidget);
    });

    testWidgets('surahs come first, then the verses', (tester) async {
      await pump(tester);
      await type(tester, 'maryam');
      final surah = tester.getTopLeft(find.text('Maryam').last).dy;
      final verses = tester.getTopLeft(find.textContaining('Di isi ayat')).dy;
      expect(surah, lessThan(verses));
    });

    testWidgets('the words found stand out in the translation', (tester) async {
      await pump(tester);
      await type(tester, 'sholat');
      final card = tester.widget<Text>(
        find
            .descendant(
              of: find.byType(VerseHitCard).first,
              matching: find.byWidgetPredicate(
                (widget) => widget is Text && widget.textSpan != null,
              ),
            )
            .first,
      );
      final bold = <String>[];
      card.textSpan!.visitChildren((span) {
        if (span is TextSpan && span.style?.fontWeight == FontWeight.w800) {
          bold.add(span.text!);
        }
        return true;
      });
      expect(bold, contains('shalat'));
    });

    testWidgets('a number or two letters only look for surahs', (tester) async {
      await pump(tester);
      for (final text in ['36', 'ya']) {
        await type(tester, text);
        expect(find.byType(VerseHitCard), findsNothing, reason: text);
        expect(find.textContaining('isi ayat:'), findsNothing, reason: text);
      }
    });

    testWidgets('says so when nothing is found', (tester) async {
      await pump(tester);
      await type(tester, 'xyzxyz');
      expect(find.text('Tidak ditemukan'), findsOneWidget);
    });

    testWidgets('in English the Arabic text is looked in and shown', (
      tester,
    ) async {
      await pump(tester, language: 'en');
      await type(tester, 'sabar');
      expect(find.byType(VerseHitCard), findsNothing);
      await type(tester, 'الحي القيوم');
      expect(find.textContaining('In the verses: '), findsOneWidget);
      expect(find.text('Qur\'an, Al-Baqarah: 255'), findsOneWidget);
      final verse = search.find('الحي القيوم').first;
      expect(find.text(verse.arabic), findsOneWidget);
      expect(find.textContaining(verse.translation), findsNothing);
    });

    testWidgets('a screen reader hears the place and the verse', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pump(tester);
      await type(tester, 'ayat kursi');
      expect(
        find.bySemanticsLabel(RegExp('^Surah Al-Baqarah, ayat 255. Allah')),
        findsOneWidget,
      );
      semantics.dispose();
    });

    for (final language in ['id', 'en']) {
      testWidgets('fits a small phone with large letters ($language)', (
        tester,
      ) async {
        await pump(tester, language: language, width: 320, textScale: 1.6);
        await type(tester, 'الحي القيوم');
        expect(find.byType(VerseHitCard), findsWidgets);
        expect(tester.takeException(), isNull);
      });
    }
  });
}

class _Settings extends SettingsNotifier {
  _Settings({required String language})
    : super(
        const SettingsRepositoryImpl(
          localDataSource: SettingsLocalDataSourceImpl(),
        ),
      ) {
    state = state.copyWith(language: language);
  }
}
