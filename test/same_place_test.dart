import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/navigation/app_routes.dart';
import 'package:solatify/core/navigation/kept_day.dart';
import 'package:solatify/core/navigation/router.dart';
import 'package:solatify/core/navigation/start_page.dart';
import 'package:solatify/features/asmaul_husna/presentation/screens/asmaul_husna_screen.dart';
import 'package:solatify/features/dhikr/presentation/screens/dhikr_screen.dart';
import 'package:solatify/features/duas/presentation/screens/duas_screen.dart';
import 'package:solatify/features/hijri_calendar/presentation/screens/hijri_calendar_screen.dart';
import 'package:solatify/features/islamic_content/presentation/screens/islamic_content_screen.dart';
import 'package:solatify/features/islamic_tips/presentation/screens/islamic_tips_screen.dart';
import 'package:solatify/features/onboarding/presentation/screens/onboarding_screen.dart';
import 'package:solatify/features/prayer_guide/presentation/screens/prayer_guide_screen.dart';
import 'package:solatify/features/prayer_schedule/presentation/screens/month_schedule_screen.dart';
import 'package:solatify/features/quran/data/bundled_quran.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/quran/presentation/screens/quran_home_screen.dart';
import 'package:solatify/features/settings/presentation/screens/adhan_recordings_screen.dart';
import 'package:solatify/features/settings/presentation/screens/privacy_screen.dart';
import 'package:solatify/features/settings/presentation/screens/settings_screen.dart';
import 'package:solatify/features/tracker/presentation/providers/tracker_provider.dart';
import 'package:solatify/features/tracker/presentation/screens/tracker_screen.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_fasting_card.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_owed_prayers_card.dart';
import 'package:solatify/main.dart';

const _alarms = MethodChannel('solatify/android_prayer_alarms');
const _notifications = MethodChannel(
  'dexterous.com/flutter/local_notifications',
);

/// Android ends the app in the background to free memory. Opened again, every
/// page is as the user left it.
void main() {
  late Directory tempDir;
  late ProviderContainer container;
  late Surah fatihah;
  setUpAll(() async => fatihah = await BundledQuran().surah(1));

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('same_place_test');
    Hive.init(tempDir.path);
    await initializeDateFormatting('id_ID', null);
    for (final name in const [
      'settings',
      'prayer_tracker',
      'location_cache',
      'quran_bookmarks',
    ]) {
      await Hive.openBox<dynamic>(name);
    }
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      ..setMockMethodCallHandler(_alarms, (call) async => null)
      ..setMockMethodCallHandler(
        _notifications,
        (call) async => call.method == 'initialize' ? true : null,
      );
    goRouter.go(AppRoutes.splash);
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      ..setMockMethodCallHandler(_alarms, null)
      ..setMockMethodCallHandler(_notifications, null);
    await Hive.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  /// Files of the app are read outside the clock of the test.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  /// As main() does it.
  Future<void> start(WidgetTester tester) async {
    container = ProviderContainer(
      overrides: [
        quranAudioProvider.overrideWith((ref) => _SilentAudio()),
        surahDetailProvider.overrideWith((ref, _) => Stream.value(fatihah)),
      ],
    );
    addTearDown(container.dispose);
    await prepareStartPage(goRouter, container);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const SolatifyApp(),
      ),
    );
    await settle(tester);
  }

  Future<void> end(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    container.dispose();
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> openPage(
    WidgetTester tester,
    String page, {
    bool isSetUp = true,
  }) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      final settings = Hive.box<dynamic>('settings');
      await settings.put('language', 'id');
      if (isSetUp) await settings.put('onboarding_completed', true);
    });
    await start(tester);
    goRouter.go(page);
    await settle(tester);
  }

  /// Ends the app and starts it again as Android does.
  Future<void> comeBack(WidgetTester tester) async {
    await settle(tester);
    final kept = await tester.getRestorationData();
    await end(tester);
    goRouter.go(AppRoutes.splash);
    await tester.restoreFrom(kept);
    await start(tester);
    expect(tester.takeException(), isNull);
  }

  /// Of the longest list that is seen on [screen].
  ScrollPosition placeOn(WidgetTester tester, Type screen) => tester
      .stateList<ScrollableState>(
        find.descendant(
          of: find.byType(screen),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                widget.axisDirection == AxisDirection.down,
          ),
        ),
      )
      .map((list) => list.position)
      .reduce((a, b) => a.maxScrollExtent >= b.maxScrollExtent ? a : b);

  for (final (page, screen) in [
    (AppRoutes.settings, SettingsScreen),
    (AppRoutes.duas, DuasScreen),
    (AppRoutes.asmaulHusna, AsmaulHusnaScreen),
    (AppRoutes.islamicTips, IslamicTipsScreen),
    (AppRoutes.dhikr, DhikrScreen),
    (AppRoutes.prayerGuide, PrayerGuideScreen),
    (AppRoutes.hijriCalendar, HijriCalendarScreen),
    (AppRoutes.privacy, PrivacyScreen),
    (AppRoutes.adhanRecordings, AdhanRecordingsScreen),
    (AppRoutes.islamicContent, IslamicContentScreen),
    (AppRoutes.tracker, TrackerScreen),
    (AppRoutes.monthSchedule, MonthScheduleScreen),
  ]) {
    testWidgets('$screen is scrolled as before', (tester) async {
      await openPage(tester, page);
      await tester.dragFrom(const Offset(180, 450), const Offset(0, -180));
      await settle(tester);
      final before = placeOn(tester, screen).pixels;
      expect(before, greaterThan(80));

      await comeBack(tester);
      expect(placeOn(tester, screen).pixels, moreOrLessEquals(before));
      await end(tester);
    });
  }

  String query(WidgetTester tester) =>
      tester.widget<TextField>(find.byType(TextField)).controller!.text;

  for (final (page, typed, found) in [
    (AppRoutes.duas, 'tidur', 'Doa Sebelum Tidur'),
    (AppRoutes.asmaulHusna, 'rahman', 'Ar Rahman'),
    (AppRoutes.quran, 'kahf', 'Al-Kahf'),
    (AppRoutes.islamicContent, 'tidur', null),
  ]) {
    testWidgets('$page still shows what was searched for', (tester) async {
      await openPage(tester, page);
      await tester.enterText(find.byType(TextField), typed);
      await settle(tester);
      if (found != null) expect(find.textContaining(found), findsWidgets);

      await comeBack(tester);
      expect(query(tester), typed);
      if (found != null) expect(find.textContaining(found), findsWidgets);
      await tester.tap(
        find.descendant(
          of: find.byType(TextField),
          matching: find.byType(IconButton),
        ),
      );
      await settle(tester);
      expect(query(tester), isEmpty);
      await end(tester);
    });
  }

  testWidgets('the list of the surahs is where it was', (tester) async {
    await openPage(tester, AppRoutes.quran);
    for (var i = 0; i < 6; i++) {
      await tester.dragFrom(const Offset(180, 500), const Offset(0, -300));
      await settle(tester);
    }
    List<String> seen() => [
      for (final text in tester.widgetList<Text>(
        find.byType(Text).hitTestable(),
      ))
        ?text.data,
    ];
    final before = seen();
    expect(before.join(' '), isNot(contains('Al-Fatihah')));
    await comeBack(tester);
    expect(seen(), before);
    await end(tester);
  });

  testWidgets('the tab of the Quran page is still open', (tester) async {
    await openPage(tester, AppRoutes.quran);
    await tester.tap(find.text('Juz'));
    await comeBack(tester);
    final tabs = tester.widget<TabBar>(
      find.descendant(
        of: find.byType(QuranHomeScreen),
        matching: find.byType(TabBar),
      ),
    );
    expect(tabs.controller!.index, 1);
    await end(tester);
  });

  testWidgets('the category of the duas is still chosen', (tester) async {
    await openPage(tester, AppRoutes.duas);
    ChoiceChip second() =>
        tester.widgetList<ChoiceChip>(find.byType(ChoiceChip)).elementAt(1);
    await tester.tap(find.byType(ChoiceChip).at(1));
    await settle(tester);
    expect(second().selected, isTrue);
    await comeBack(tester);
    expect(second().selected, isTrue);
    await end(tester);
  });

  testWidgets('the chosen day of the schedule is kept', (tester) async {
    await openPage(tester, AppRoutes.schedule);
    // Tomorrow here may be today in the city of the app.
    final other = DateTime.now().add(const Duration(days: 2));
    await tester.tap(find.text('${other.day}').first);
    await comeBack(tester);
    // Shown only while another day than today is chosen.
    expect(find.text('Hari ini'), findsOneWidget);
    await end(tester);
  });

  testWidgets('the month that was turned to is kept', (tester) async {
    await openPage(tester, AppRoutes.monthSchedule);
    String title() => tester
        .widgetList<Text>(
          find.descendant(
            of: find.ancestor(
              of: find.byTooltip('Bulan berikutnya'),
              matching: find.byType(Row),
            ),
            matching: find.byType(Text),
          ),
        )
        .first
        .data!;
    final first = title();
    await tester.tap(find.byTooltip('Bulan berikutnya'));
    await settle(tester);
    final next = title();
    expect(next, isNot(first));
    await comeBack(tester);
    expect(title(), next);
    await end(tester);
  });

  testWidgets('the tracker is still on the day that is being filled in', (
    tester,
  ) async {
    await openPage(tester, AppRoutes.tracker);
    final now = DateTime.now();
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    container.read(trackerSelectedDateProvider.notifier).show(yesterday);
    await container.read(trackerProvider.notifier).loadLogForDate(yesterday);

    await comeBack(tester);
    expect(container.read(trackerSelectedDateProvider), yesterday);
    final log = container.read(trackerProvider).requireValue;
    expect(DateUtils.isSameDay(log.date, yesterday), isTrue);
    await end(tester);
  });

  testWidgets('the setup goes on at its step', (tester) async {
    await openPage(tester, AppRoutes.onboarding, isSetUp: false);
    await tester.tap(find.text('LANJUT'));
    await settle(tester);
    final step = find.text('Langkah 2 dari 4');
    final page = tester.widget<PageView>(find.byType(PageView)).controller!;
    expect(page.page, 1);
    await comeBack(tester);
    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(tester.widget<PageView>(find.byType(PageView)).controller!.page, 1);
    expect(step.evaluate().length, lessThanOrEqualTo(1));
    // Back leads to the first step, not out of the app.
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(tester.widget<PageView>(find.byType(PageView)).controller!.page, 0);
    await end(tester);
  });

  group('what was typed in a dialog is there when it is opened again', () {
    Future<void> tap(WidgetTester tester, Finder what) async {
      await tester.ensureVisible(what);
      await settle(tester);
      await tester.tap(what);
      await settle(tester);
    }

    Finder on(Type card, String button) =>
        find.descendant(of: find.byType(card), matching: find.text(button));

    TextField field(WidgetTester tester) => tester.widget<TextField>(
      find.byWidgetPredicate((w) => w is TextField && w.enabled != false).first,
    );

    Future<void> surah(WidgetTester tester, String choice) async {
      await tap(tester, find.text('Aa'));
      await tap(tester, find.text(choice));
    }

    for (final (name, page, typed, open) in <_Dialog>[
      (
        'the goal of the tally',
        AppRoutes.dhikrTally,
        '70',
        (tester) => tap(tester, find.text('Lainnya...')),
      ),
      (
        'a new habit',
        AppRoutes.tracker,
        'Istigfar',
        (tester) => tap(tester, find.text('Tambah Habit')),
      ),
      (
        'another name for a habit',
        AppRoutes.tracker,
        'Tilawah',
        (tester) async {
          await tap(tester, find.text('Kelola'));
          await tap(tester, find.byTooltip('Ubah nama Sedekah'));
        },
      ),
      (
        'prayers to make up',
        AppRoutes.tracker,
        '12',
        (tester) => tap(tester, on(TrackerOwedPrayersCard, 'Ubah jumlah')),
      ),
      (
        'fasts to make up',
        AppRoutes.tracker,
        '9',
        (tester) => tap(tester, on(TrackerFastingCard, 'Ubah jumlah')),
      ),
      (
        'the number of a verse',
        AppRoutes.quranSurah(1),
        '5',
        (tester) => tap(tester, find.text('Ayat 1 / 7')),
      ),
      (
        'the verses to repeat',
        AppRoutes.quranSurah(1),
        '3',
        (tester) => surah(tester, 'Ulangi ayat'),
      ),
      (
        'the sleep timer',
        AppRoutes.quranSurah(1),
        '25',
        (tester) => surah(tester, 'Timer tidur'),
      ),
      (
        'the correction of a prayer',
        AppRoutes.settings,
        '7',
        (tester) async {
          // The sheet with the prayers stays open when the dialog closes.
          final asr = find.text('Koreksi Ashar');
          if (asr.evaluate().isEmpty) {
            await tap(tester, find.text('Koreksi Waktu Salat'));
          }
          await tap(tester, asr);
        },
      ),
      (
        'a city',
        AppRoutes.schedule,
        'bandung',
        (tester) => tap(tester, find.byTooltip('Ubah Lokasi')),
      ),
    ]) {
      testWidgets(name, (tester) async {
        await tester.runAsync(
          () => Hive.box<dynamic>(
            'settings',
          ).put('tracker_custom_habits', ['Sedekah']),
        );
        await openPage(tester, page);
        await open(tester);
        final first = find.byWidget(field(tester));
        final before = field(tester).controller!.text;
        await tester.enterText(first, typed);
        await comeBack(tester);

        // Not in the way of somebody who only looks at a prayer time.
        expect(find.byType(TextField), findsNothing);
        await open(tester);
        expect(field(tester).controller!.text, typed);

        // Closed without saving, as always.
        await tester.binding.handlePopRoute();
        await settle(tester);
        expect(find.byType(TextField), findsNothing);
        await open(tester);
        expect(field(tester).controller!.text, before);
        expect(tester.takeException(), isNull);
        await end(tester);
      });
    }
  });

  test('a chosen day counts no longer on the next day', () {
    var today = DateTime(2026, 12, 24, 22);
    final day = RestorableChosenDay(now: () => today)..initWithValue(null);
    addTearDown(day.dispose);
    expect(day.fromPrimitives([20261224, 20261231]), DateTime(2026, 12, 31));
    expect(day.fromPrimitives([20261224, null]), isNull);
    today = DateTime(2026, 12, 25, 5);
    expect(day.fromPrimitives([20261224, 20261231]), isNull);
    expect(day.fromPrimitives('something else'), isNull);
  });
}

typedef _Dialog = (
  String name,
  String page,
  String typed,
  Future<void> Function(WidgetTester tester) open,
);

class _SilentAudio extends QuranAudioNotifier {
  _SilentAudio() : super.withoutPlayer(QuranAudioState());
}
