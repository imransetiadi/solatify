import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/navigation/app_routes.dart';
import 'package:solatify/core/navigation/router.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/settings/presentation/widgets/backup_section.dart';
import 'package:solatify/features/settings/presentation/widgets/prayer_corrections_sheet.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_habit_sheets.dart';

import 'support/cut_texts.dart';

const _upright = Size(320, 568);
const _sideways = Size(568, 320);

/// A small phone, or any phone whose texts and buttons are set to the largest
/// size in Android.
void main() {
  setUpAll(loadPhoneFonts);

  setUp(() async {
    await initializeDateFormatting('id_ID', null);
    for (final name in [
      HiveService.settingsBoxName,
      HiveService.trackerBoxName,
      HiveService.locationBoxName,
      HiveService.quranDetailBoxName,
      HiveService.quranBookmarksBoxName,
    ]) {
      await Hive.openBox<dynamic>(name, bytes: Uint8List(0));
    }
  });
  tearDown(Hive.close);

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// With the bars of the system, and the camera on the left when the phone
  /// lies on its side.
  Future<void> turn(WidgetTester tester, Size size) async {
    final isSideways = size.width > size.height;
    tester.view.physicalSize = size;
    tester.view.padding = tester.view.viewPadding = FakeViewPadding(
      top: 24,
      bottom: isSideways ? 24 : 48,
      left: isSideways ? 40 : 0,
      right: isSideways ? 40 : 0,
    );
    await settle(tester);
  }

  Widget app({
    Widget? home,
    required double textScale,
    List<Override> overrides = const [],
  }) {
    Widget builder(BuildContext context, Widget? child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    );
    const localizations = [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ];
    return ProviderScope(
      key: UniqueKey(),
      overrides: overrides,
      child: home == null
          ? MaterialApp.router(
              theme: phoneTheme(AppTheme.lightTheme),
              locale: const Locale('id'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: localizations,
              builder: builder,
              routerConfig: goRouter,
            )
          : MaterialApp(
              theme: phoneTheme(AppTheme.lightTheme),
              locale: const Locale('id'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: localizations,
              builder: builder,
              home: home,
            ),
    );
  }

  Future<void> open(
    WidgetTester tester,
    String route,
    Size size, {
    double textScale = 1,
    List<Override> overrides = const [],
  }) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    goRouter.go(route);
    await turn(tester, size);
    await tester.pumpWidget(app(textScale: textScale, overrides: overrides));
    // Without this the content of the pages stays away in fake time.
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await settle(tester);
  }

  // By its header, which stands above the list.
  final pages = <String, Finder>{
    AppRoutes.duas: find.byType(TextField, skipOffstage: false),
    AppRoutes.asmaulHusna: find.byType(TextField, skipOffstage: false),
    AppRoutes.hijriCalendar: find.text(
      'Hari Raya & Event Islam Mendatang',
      skipOffstage: false,
    ),
  };
  final list = find.byType(CustomScrollView);

  testWidgets('the chips of the tips scroll away too', (tester) async {
    await open(tester, AppRoutes.islamicTips, _sideways);
    final chip = find.text('Semua', skipOffstage: false);
    final before = tester.getTopLeft(chip).dy;
    await tester.drag(list, const Offset(0, -100));
    await settle(tester);
    expect(tester.getTopLeft(chip).dy, lessThan(before - 60));
    expect(tester.takeException(), isNull);
  });

  testWidgets('no word is broken on the dhikr cards with large text', (
    tester,
  ) async {
    for (final size in [_upright, const Size(344, 882)]) {
      await open(tester, AppRoutes.dhikr, size, textScale: 1.5);
      expect(cutTexts(tester), isNot(contains('Ketuk untuk menghitung')));
      expect(tester.takeException(), isNull);
    }
  });

  // Half of a split screen, with the bar of the recitation in it.
  testWidgets('the counter of the dhikr fits in half a screen', (tester) async {
    await open(
      tester,
      '${AppRoutes.dhikr}?tab=counter',
      const Size(411, 300),
      textScale: 1.5,
      overrides: [
        quranAudioProvider.overrideWith(
          (_) => QuranAudioNotifier.withoutPlayer(
            QuranAudioState(
              playingSurah: 18,
              playingSurahName: 'Al-Kahf',
              playingVerse: 3,
              isPlaying: true,
            ),
          ),
        ),
      ],
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(SingleChildScrollView), findsWidgets);
  });

  testWidgets('the tabs of the dhikr have icons only while upright', (
    tester,
  ) async {
    final icon = find.descendant(
      of: find.byType(TabBar),
      matching: find.byType(Icon),
    );
    await open(tester, AppRoutes.dhikr, _upright);
    expect(icon, findsNWidgets(4));
    await turn(tester, _sideways);
    expect(icon, findsNothing);
    expect(tester.getSize(find.byType(TabBar)).height, lessThan(50));
    expect(find.text('Penghitung'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final MapEntry(key: route, value: header) in pages.entries) {
    for (final textScale in [1.0, 1.5]) {
      testWidgets('$route, text x$textScale: on its side the page belongs to '
          'the list', (tester) async {
        await open(tester, route, _sideways, textScale: textScale);
        expect(tester.takeException(), isNull);
        expect(header, findsOneWidget);
        // It had 0 to 44 while the header and the bar stood still.
        expect(tester.getSize(list).height, greaterThan(180));

        final before = tester.getTopLeft(header).dy;
        await tester.drag(list, const Offset(0, -100));
        await settle(tester);
        expect(tester.getTopLeft(header).dy, lessThan(before - 60));
      });
    }

    testWidgets('$route: upright the header stands still', (tester) async {
      await open(tester, route, _upright);
      final before = tester.getTopLeft(header);
      await tester.drag(list, const Offset(0, -100));
      await settle(tester);
      expect(tester.getTopLeft(header), before);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('turning the phone keeps the search, the keyboard and the '
      'place in the list', (tester) async {
    await open(tester, AppRoutes.duas, _upright);
    await tester.enterText(find.byType(TextField), 'doa');
    await settle(tester);
    double offset() => tester
        .state<ScrollableState>(
          find.descendant(of: list, matching: find.byType(Scrollable)).first,
        )
        .position
        .pixels;
    // Not a drag, which puts the keyboard away.
    tester
        .state<ScrollableState>(
          find.descendant(of: list, matching: find.byType(Scrollable)).first,
        )
        .position
        .jumpTo(300);
    await settle(tester);

    for (final size in [_sideways, _upright]) {
      await turn(tester, size);
      final field = tester.widget<TextField>(
        find.byType(TextField, skipOffstage: false),
      );
      expect(field.controller!.text, 'doa');
      expect(field.focusNode!.hasFocus, isTrue);
      expect(tester.testTextInput.hasAnyClients, isTrue);
      expect(offset(), 300);
    }
  });

  testWidgets('a search without a hit fits on its side', (tester) async {
    for (final route in [AppRoutes.duas, AppRoutes.asmaulHusna]) {
      await open(tester, route, _sideways, textScale: 1.5);
      await tester.enterText(find.byType(TextField), 'motor');
      await settle(tester);
      expect(tester.takeException(), isNull);
      final button = find.bySubtype<FilledButton>(skipOffstage: false);
      await tester.ensureVisible(button);
      await settle(tester);
      expect(tester.getRect(button).bottom, lessThanOrEqualTo(296));
      await tester.tap(button);
      await settle(tester);
      expect(find.text('motor'), findsNothing);
      expect(button, findsNothing);
    }
  });

  testWidgets('the menu stands at the side only while the phone lies on its '
      'side', (tester) async {
    await open(tester, AppRoutes.duas, _upright);
    expect(find.byType(NavigationBar), findsOneWidget);
    await turn(tester, _sideways);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(NavigationRail), findsOneWidget);
    // Half of a split screen, as wide as it is high.
    await turn(tester, const Size(411, 400));
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  final dialogs = <String, (Widget, Finder)>{
    'restoring a backup': (
      const SingleChildScrollView(child: BackupSection()),
      find.text('Pulihkan dari file'),
    ),
    'resetting the corrections': (
      Consumer(
        builder: (context, ref, _) => TextButton(
          onPressed: () => resetPrayerCorrections(context, ref),
          child: const Text('open'),
        ),
      ),
      find.text('open'),
    ),
    'deleting a habit': (
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showTrackerManageHabitSheet(
            context,
            customHabits: ['Membaca buku tafsir bersama keluarga sesudah Isya'],
            onRenameHabit: (_, _) {},
            onDeleteHabit: (_) {},
          ),
          child: const Text('open'),
        ),
      ),
      find.text('open'),
    ),
  };
  for (final MapEntry(key: name, value: (page, opener)) in dialogs.entries) {
    testWidgets('the question before $name can be read on its side', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await turn(tester, _sideways);
      await tester.pumpWidget(app(home: Scaffold(body: page), textScale: 1.5));
      await settle(tester);
      await tester.ensureVisible(opener);
      await tester.tap(opener);
      await settle(tester);
      if (name == 'deleting a habit') {
        await tester.tap(find.byIcon(Icons.delete_outline));
        await settle(tester);
      }
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(cutTexts(tester), isEmpty);
      expect(tester.takeException(), isNull);
    });
  }
}
