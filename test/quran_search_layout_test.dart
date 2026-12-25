import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/features/quran/data/bundled_quran.dart';
import 'package:solatify/features/quran/domain/khatam_plan.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';
import 'package:solatify/features/quran/domain/verse_search.dart';
import 'package:solatify/features/quran/presentation/khatam_provider.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/quran/presentation/screens/quran_home_screen.dart';
import 'package:solatify/features/quran/presentation/verse_search_provider.dart';
import 'package:solatify/features/quran/presentation/widgets/khatam_card.dart';

/// The Qur'an page on a phone of 360 x 640 with both cards above the list.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<Surah> surahs;
  late VerseSearch search;
  setUpAll(() async {
    surahs = await BundledQuran().surahList();
    search = await BundledQuran().verseSearch();
  });

  const keyboard = 260.0;
  const height = 592.0;

  Future<void> pump(WidgetTester tester, {bool animations = true}) async {
    tester.view.physicalSize = const Size(360, height);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        FakeAccessibilityFeatures(disableAnimations: !animations);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          surahListProvider.overrideWith((ref) => surahs),
          verseSearchProvider.overrideWith((ref) => search),
          khatamPlanProvider.overrideWith((ref) => _Plan()),
          quranBookmarksProvider.overrideWith((ref) => _Bookmarks()),
        ],
        child: const MaterialApp(
          locale: Locale('id'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: QuranHomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String text) async {
    tester.view.viewInsets = const FakeViewPadding(bottom: keyboard);
    await tester.enterText(find.byType(TextField), text);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
  }

  for (final animations in [true, false]) {
    testWidgets('results are above the keyboard, animations $animations', (
      tester,
    ) async {
      await pump(tester, animations: animations);
      expect(find.byType(KhatamCard).hitTestable(), findsOneWidget);
      await type(tester, 'ayat kursi');
      final hit = find.text('QS. Al-Baqarah: 255');
      expect(hit.hitTestable(), findsOneWidget);
      expect(tester.getBottomLeft(hit).dy, lessThan(height - keyboard));
      expect(find.byType(TextField).hitTestable(), findsOneWidget);

      await tester.tap(find.byTooltip('Hapus pencarian'));
      await tester.pumpAndSettle();
      expect(find.byType(KhatamCard).hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the search field stays in reach far down the list, and '
      'results start at the first one', (tester) async {
    await pump(tester);
    for (var i = 0; i < 4; i++) {
      await tester.drag(find.byType(TabBarView), const Offset(0, -400));
      await tester.pumpAndSettle();
    }
    expect(find.text('Al-Fatihah').hitTestable(), findsNothing);
    expect(find.byType(TextField).hitTestable(), findsOneWidget);
    await type(tester, 'al');
    expect(find.text('Al-Fatihah').hitTestable(), findsOneWidget);
  });

  testWidgets('the tabs do not cover the start of another list', (
    tester,
  ) async {
    await pump(tester);
    for (var i = 0; i < 4; i++) {
      await tester.drag(find.byType(TabBarView), const Offset(0, -400));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Juz'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Juz 1')).dy,
      greaterThan(tester.getBottomLeft(find.byType(TabBar)).dy),
    );
  });

  group('on its side', () {
    final field = find.byType(TextField, skipOffstage: false);

    testWidgets('the search field makes room for the list', (tester) async {
      await pump(tester);
      tester.view.physicalSize = const Size(640, 360);
      await tester.pumpAndSettle();
      expect(field.hitTestable(), findsOneWidget);
      // From below the app bar: the cards leave little of the tabs in view.
      for (var i = 0; i < 3; i++) {
        await tester.dragFrom(const Offset(320, 300), const Offset(0, -200));
        await tester.pumpAndSettle();
      }
      expect(field.hitTestable(), findsNothing);
      // The tabs stand at the top.
      expect(find.byType(TabBar).hitTestable(), findsOneWidget);
      expect(tester.getSize(find.byType(TabBarView)).height, greaterThan(240));
    });

    testWidgets('results follow the search field', (tester) async {
      await pump(tester);
      tester.view.physicalSize = const Size(640, 360);
      await tester.pumpAndSettle();
      await tester.enterText(field, 'ayat kursi');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(field.hitTestable(), findsOneWidget);
      expect(find.byType(KhatamCard), findsNothing);
      expect(find.text('QS. Al-Baqarah: 255').hitTestable(), findsOneWidget);
    });

    testWidgets('turning the phone keeps the search and the keyboard', (
      tester,
    ) async {
      await pump(tester);
      await type(tester, 'ayat kursi');
      tester.view.viewInsets = FakeViewPadding.zero;
      for (final size in [const Size(640, 360), const Size(360, 640)]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        expect(field.hitTestable(), findsOneWidget);
        expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
        expect(find.text('QS. Al-Baqarah: 255').hitTestable(), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('nothing overflows with the keyboard open in landscape', (
    tester,
  ) async {
    await pump(tester);
    tester.view.physicalSize = const Size(640, 340);
    await type(tester, 'ayat kursi');
    expect(tester.takeException(), isNull);
  });
}

class _Plan extends KhatamPlanNotifier {
  _Plan() {
    state = KhatamPlan(lastDay: DateTime.now(), finished: const {});
  }
}

class _Bookmarks extends QuranBookmarksNotifier {
  _Bookmarks() {
    state = QuranBookmarksState(
      bookmarkedKeys: const {},
      lastReadSurah: 2,
      lastReadVerse: 5,
      lastReadSurahName: 'Al-Baqarah',
    );
  }
}
