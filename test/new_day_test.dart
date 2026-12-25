import 'dart:io';

import 'package:adhan/adhan.dart' show HighLatitudeRule;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/today_provider.dart';
import 'package:solatify/features/dhikr/presentation/screens/dhikr_screen.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_event.dart';
import 'package:solatify/features/hijri_calendar/presentation/providers/hijri_calendar_provider.dart';
import 'package:solatify/features/hijri_calendar/presentation/screens/hijri_calendar_screen.dart';
import 'package:solatify/features/home/presentation/providers/countdown_provider.dart';
import 'package:solatify/features/islamic_tips/presentation/providers/tips_provider.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/location_entity.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/prayer_times_state_entity.dart';
import 'package:solatify/features/prayer_schedule/domain/repositories/location_repository.dart';
import 'package:solatify/features/prayer_schedule/domain/usecases/calculate_prayer_times.dart';
import 'package:solatify/features/prayer_schedule/domain/usecases/update_location.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/prayer_times_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/screens/prayer_schedule_screen.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// The app stays alive in the background for days. These tests leave a page
/// open, move the clock and come back.
void main() {
  tzdata.initializeTimeZones();

  late Directory tempDir;
  late DateTime now;

  setUp(() async {
    await initializeDateFormatting();
    tempDir = Directory.systemTemp.createTempSync('new_day_test');
    Hive.init(tempDir.path);
    final box = await Hive.openBox<dynamic>(HiveService.settingsBoxName);
    await box.put('language', 'id');
  });

  tearDown(() async {
    await Hive.close();
    tempDir.deleteSync(recursive: true);
  });

  Future<void> pump(
    WidgetTester tester,
    Widget home, {
    List<Override> overrides = const [],
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [clockProvider.overrideWithValue(() => now), ...overrides],
        child: MaterialApp(
          locale: const Locale('id'),
          supportedLocales: const [Locale('id'), Locale('en')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: home,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Leaves the app and opens it again at [time].
  Future<void> comeBackAt(WidgetTester tester, DateTime time) async {
    const away = [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ];
    away.forEach(tester.binding.handleAppLifecycleStateChanged);
    now = time;
    [
      ...away.reversed.skip(1),
      AppLifecycleState.resumed,
    ].forEach(tester.binding.handleAppLifecycleStateChanged);
    await tester.pumpAndSettle();
  }

  group('today', () {
    testWidgets('moves on at midnight and when the app comes back', (
      tester,
    ) async {
      now = DateTime(2026, 12, 22, 23, 50);
      final days = <DateTime>[];
      await pump(
        tester,
        Consumer(
          builder: (context, ref, _) {
            days.add(ref.watch(todayProvider));
            return const SizedBox();
          },
        ),
      );

      now = DateTime(2026, 12, 23);
      await tester.pump(const Duration(minutes: 10));
      await tester.pump();
      await comeBackAt(tester, DateTime(2026, 12, 23, 8));
      await comeBackAt(tester, DateTime(2026, 12, 25, 5, 30));

      expect(days, [
        DateTime(2026, 12, 22),
        DateTime(2026, 12, 23),
        DateTime(2026, 12, 25),
      ]);
    });
  });

  group('prayer schedule', () {
    String dayText(DateTime date) =>
        DateFormat('EEEE, d MMMM yyyy', 'id_ID').format(date);

    testWidgets('follows today', (tester) async {
      now = _jakarta(2026, 12, 22, 17, 30);
      await pump(tester, const PrayerScheduleScreen());
      expect(find.text(dayText(now)), findsOneWidget);

      await comeBackAt(tester, _jakarta(2026, 12, 23, 5, 30));

      expect(find.text(dayText(now)), findsOneWidget);
      expect(find.text(dayText(DateTime(2026, 12, 22))), findsNothing);
      // The button that leads back to today.
      expect(find.text('Hari ini'), findsNothing);
    });

    testWidgets('stays on another day that was picked', (tester) async {
      now = _jakarta(2026, 12, 22, 17, 30);
      await pump(tester, const PrayerScheduleScreen());
      await tester.tap(find.text('25'));
      await tester.pumpAndSettle();

      await comeBackAt(tester, _jakarta(2026, 12, 23, 5, 30));
      expect(find.text(dayText(DateTime(2026, 12, 25))), findsOneWidget);

      await tester.tap(find.text('Hari ini'));
      await tester.pumpAndSettle();
      expect(find.text(dayText(now)), findsOneWidget);
    });

    testWidgets('shows the day and the times of a city far away', (
      tester,
    ) async {
      final place = locationProvider.overrideWith(
        (ref) => LocationNotifier(_Phoenix(), UpdateLocation(_Phoenix())),
      );
      Future<void> check(DateTime phone, DateTime cityDay) async {
        now = phone;
        await tester.pumpWidget(const SizedBox());
        await pump(tester, const PrayerScheduleScreen(), overrides: [place]);
        expect(find.text(dayText(cityDay)), findsOneWidget);
        // Sunrise in Phoenix moves by a minute from day to day.
        final sunrise = PrayerCalculationService.calculateSunrise(
          latitude: 33.4484,
          longitude: -112.0740,
          date: tz.TZDateTime(
            tz.getLocation('America/Phoenix'),
            cityDay.year,
            cityDay.month,
            cityDay.day,
            9,
          ),
          method: 'Kemenag',
          timezoneName: 'America/Phoenix',
        );
        expect(find.text(DateFormat('HH:mm').format(sunrise)), findsOneWidget);
      }

      // 14 hours ahead: 17:30 in Jakarta is 03:30 of the same day there,
      await check(_jakarta(2026, 12, 25, 17, 30), DateTime(2026, 12, 25));
      // and 08:00 is still the evening before.
      await check(_jakarta(2026, 12, 25, 8), DateTime(2026, 12, 24));
    });

    testWidgets('marks another prayer as the next when one begins', (
      tester,
    ) async {
      final times = PrayerCalculationService.calculatePrayerTimes(
        latitude: -6.2088,
        longitude: 106.8456,
        date: DateTime(2026, 12, 22, 12),
        method: 'Kemenag',
        timezoneName: 'Asia/Jakarta',
      );
      late _FixedCountdown countdown;
      now = times['dzuhur']!.subtract(const Duration(minutes: 1)).toLocal();
      await pump(
        tester,
        PrayerScheduleScreen(initialDate: DateUtils.dateOnly(now)),
        overrides: [
          countdownProvider.overrideWith(
            (ref) =>
                countdown = _FixedCountdown(ref)
                  ..next = ('dzuhur', times['dzuhur']!),
          ),
        ],
      );
      expect(find.bySemanticsLabel(RegExp('Dzuhur.*Berikutnya')), findsOne);

      now = times['dzuhur']!.add(const Duration(minutes: 1)).toLocal();
      countdown.next = ('ashar', times['ashar']!);
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(RegExp('Dzuhur.*Berikutnya')), findsNothing);
      expect(find.bySemanticsLabel(RegExp('Ashar.*Berikutnya')), findsOne);
    });
  });

  testWidgets('a page opened just past midnight has the new times', (
    tester,
  ) async {
    now = _jakarta(2026, 12, 22, 23, 59);
    late WidgetRef ref;
    late StateSetter setState;
    var isOpen = false;
    int? day;
    CountdownState? countdown;
    await pump(
      tester,
      Consumer(
        builder: (context, widgetRef, _) => StatefulBuilder(
          builder: (context, set) {
            ref = widgetRef;
            setState = set;
            day = ref.watch(prayerTimesProvider).todayTimes['subuh']?.day;
            if (isOpen) countdown = ref.watch(countdownProvider);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(day, 22);

    // The schedule renews itself a minute after midnight.
    now = _jakarta(2026, 12, 23, 0, 0).add(const Duration(seconds: 20));
    setState(() => isOpen = true);
    await tester.pump();
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(day, 23);
    expect(countdown!.nextPrayerKey, 'subuh');
    expect(countdown!.nextPrayerAt!.day, 23);
    await tester.pumpWidget(const SizedBox());
  });

  group('dhikr', () {
    // The schedule asks the real clock whether it is out of date.
    final today = DateUtils.dateOnly(DateTime.now());
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    String keyOf(DateTime day) =>
        'dhikr_counts_${DateFormat('yyyy-MM-dd').format(day)}';
    Box<dynamic> box() => Hive.box<dynamic>(HiveService.settingsBoxName);

    Future<void> openDhikr(WidgetTester tester, {DhikrTab? startTab}) async {
      tester.view.physicalSize = const Size(800, 6000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final times = prayerTimesProvider.overrideWith(
        (ref) => PrayerTimesNotifier(ref, _TimesOf(() => now)),
      );
      // The schedule is there before anyone can open the page.
      await pump(
        tester,
        Consumer(
          builder: (context, ref, _) {
            ref.watch(prayerTimesProvider);
            return const SizedBox();
          },
        ),
        overrides: [times],
      );
      await pump(tester, DhikrScreen(startTab: startTab), overrides: [times]);
    }

    Future<void> count(WidgetTester tester) async {
      await tester.runAsync(() async {
        await tester.tap(find.byIcon(Icons.touch_app_rounded).first);
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();
    }

    int tab(WidgetTester tester) =>
        DefaultTabController.of(tester.element(find.byType(TabBar))).index;

    testWidgets('starts anew on the next day', (tester) async {
      now = yesterday.add(const Duration(hours: 17, minutes: 30));
      await openDhikr(tester);
      expect(tab(tester), 1);
      await count(tester);
      final evening = box().get(keyOf(yesterday)) as Map;
      expect(evening['evening'], hasLength(1));

      await comeBackAt(
        tester,
        today.add(const Duration(hours: 5, minutes: 30)),
      );
      expect(tab(tester), 0);

      await count(tester);
      final stored = box().get(keyOf(today)) as Map;
      expect(stored['evening'], isEmpty);
      expect(stored['morning'], hasLength(1));
      expect(box().containsKey(keyOf(yesterday)), isFalse);
    });

    testWidgets('keeps the counts when the app comes back the same day', (
      tester,
    ) async {
      now = yesterday.add(const Duration(hours: 17, minutes: 30));
      await openDhikr(tester);
      await count(tester);
      await comeBackAt(tester, now.add(const Duration(hours: 1)));
      await count(tester);

      final stored = (box().get(keyOf(yesterday)) as Map)['evening'] as Map;
      expect(stored.values.fold<int>(0, (sum, n) => sum + (n as int)), 2);
    });

    testWidgets('counting over midnight goes on with the same day', (
      tester,
    ) async {
      now = yesterday.add(const Duration(hours: 23, minutes: 59));
      await openDhikr(tester);
      await count(tester);
      now = today.add(const Duration(minutes: 1));
      await count(tester);

      expect(box().containsKey(keyOf(today)), isFalse);
      expect(box().containsKey(keyOf(yesterday)), isTrue);
    });

    group('after the prayer', () {
      Future<void> open(WidgetTester tester) =>
          openDhikr(tester, startTab: DhikrTab.afterPrayer);
      Map<dynamic, dynamic> stored() =>
          (box().get('dhikr_after_prayer') as Map)['counts'] as Map;
      // The first of the four is the istighfar, three times.
      Finder said(int times) => find.text('$times / 3');

      testWidgets('is kept until the next prayer time', (tester) async {
        now = yesterday.add(const Duration(hours: 18, minutes: 15));
        await open(tester);
        await count(tester);
        await count(tester);
        expect(stored(), {'1': 2});

        await tester.pumpWidget(const SizedBox());
        now = yesterday.add(const Duration(hours: 18, minutes: 59));
        await open(tester);
        expect(said(2), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        now = yesterday.add(const Duration(hours: 19));
        await open(tester);
        expect(said(0), findsOneWidget);
        await count(tester);
        expect(stored(), {'1': 1});
      });

      testWidgets('starts anew when the app comes back at the next prayer', (
        tester,
      ) async {
        now = yesterday.add(const Duration(hours: 12, minutes: 20));
        await open(tester);
        await count(tester);
        await comeBackAt(tester, now.add(const Duration(minutes: 30)));
        expect(said(1), findsOneWidget);

        await comeBackAt(tester, yesterday.add(const Duration(hours: 15)));
        expect(said(0), findsOneWidget);
      });

      testWidgets('of Isha outlasts midnight, up to Fajr', (tester) async {
        now = yesterday.add(const Duration(hours: 23, minutes: 50));
        await open(tester);
        await count(tester);
        await tester.pumpWidget(const SizedBox());
        now = today.add(const Duration(minutes: 10));
        await open(tester);
        expect(said(1), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        now = today.add(const Duration(hours: 4, minutes: 30));
        await open(tester);
        expect(said(0), findsOneWidget);
      });

      testWidgets('leaves the counts of the evening alone', (tester) async {
        now = yesterday.add(const Duration(hours: 15, minutes: 30));
        await openDhikr(tester);
        await count(tester);
        await tester.pumpWidget(const SizedBox());
        await open(tester);
        await count(tester);
        expect((box().get(keyOf(yesterday)) as Map)['evening'], hasLength(1));

        await comeBackAt(
          tester,
          yesterday.add(const Duration(hours: 18, minutes: 5)),
        );
        await tester.tap(find.text('Petang'));
        await tester.pumpAndSettle();
        expect(find.text('0 dari 5 selesai'), findsNothing);
      });

      testWidgets('ignores what cannot be read', (tester) async {
        now = yesterday.add(const Duration(hours: 12, minutes: 20));
        for (final broken in <Object>[
          'x',
          {'until': 'soon', 'counts': 3},
          {
            'until': yesterday.add(const Duration(days: 1)),
            'counts': {'1': 2},
          },
          {
            'until': today.millisecondsSinceEpoch,
            'counts': {'a': 2, '1': 'b'},
          },
        ]) {
          await tester.runAsync(() => box().put('dhikr_after_prayer', broken));
          await open(tester);
          expect(said(0), findsOneWidget, reason: '$broken');
          await tester.pumpWidget(const SizedBox());
        }
      });

      test('ends at midnight where there are no prayer times', () {
        final noon = DateTime(2026, 12, 23, 12);
        expect(nextPrayerStart(noon, const []), DateTime(2026, 12, 24));
        expect(
          nextPrayerStart(noon, [
            DateTime(2026, 12, 23, 18),
            noon,
            DateTime(2026, 12, 23, 15),
          ]),
          DateTime(2026, 12, 23, 15),
        );
      });
    });
  });

  testWidgets('the Hijri calendar counts down to the new day', (tester) async {
    now = DateTime(2026, 12, 22, 17, 30);
    await pump(
      tester,
      const HijriCalendarScreen(),
      overrides: [
        hijriEventsProvider.overrideWith(
          (ref) async => [
            HijriEvent(
              id: 1,
              nameAr: 'الإسراء والمعراج',
              nameId: 'Isra Mikraj',
              gregorianDate: DateTime(2027, 1, 5),
              hijriYear: 1448,
              hijriMonth: 7,
              hijriDay: 27,
              description: 'Peristiwa Isra Mikraj',
              isImportant: true,
            ),
          ],
        ),
      ],
    );
    expect(find.text('14 hari lagi'), findsOneWidget);

    await comeBackAt(tester, DateTime(2026, 12, 23, 5, 30));
    expect(find.text('13 hari lagi'), findsOneWidget);
  });

  testWidgets('the tip of the day changes', (tester) async {
    now = DateTime(2026, 12, 22, 17, 30);
    final shown = <int>[];
    await pump(
      tester,
      Consumer(
        builder: (context, ref, _) {
          if (ref.watch(randomTipProvider).valueOrNull case final tip?
              when shown.isEmpty || shown.last != tip.id) {
            shown.add(tip.id);
          }
          return const SizedBox();
        },
      ),
    );
    expect(shown, hasLength(1));

    await comeBackAt(tester, DateTime(2026, 12, 23, 5, 30));
    expect(shown, hasLength(2));
  });
}

DateTime _jakarta(
  int year,
  int month,
  int day, [
  int hour = 0,
  int minute = 0,
]) => tz.TZDateTime(
  tz.getLocation('Asia/Jakarta'),
  year,
  month,
  day,
  hour,
  minute,
);

class _Phoenix implements LocationRepository {
  @override
  Future<LocationEntity> getCachedLocation() async => const LocationEntity(
    latitude: 33.4484,
    longitude: -112.0740,
    city: 'Phoenix',
    country: 'Arizona, Amerika Serikat',
    timezoneName: 'America/Phoenix',
  );

  @override
  Future<LocationEntity?> getCurrentLocation() async => null;

  @override
  Future<void> cacheLocation(LocationEntity location) async {}

  @override
  Future<LocationEntity?> completeName(LocationEntity location) async => null;
}

class _FixedCountdown extends CountdownNotifier {
  _FixedCountdown(super.ref);

  /// The key of a prayer and its time.
  (String, DateTime)? _next;

  set next((String, DateTime)? prayer) {
    _next = prayer;
    state = state;
  }

  @override
  set state(CountdownState value) => super.state = CountdownState(
    activePrayerName: value.activePrayerName,
    nextPrayerName: value.nextPrayerName,
    nextPrayerKey: _next?.$1 ?? '',
    nextPrayerAt: _next?.$2,
    remainingDuration: value.remainingDuration,
    formattedTime: value.formattedTime,
  );
}

/// The same times every day, on the day of [clock].
class _TimesOf extends CalculatePrayerTimes {
  const _TimesOf(this.clock);

  final DateTime Function() clock;

  @override
  PrayerTimesStateEntity execute({
    required double latitude,
    required double longitude,
    required String country,
    String? timezoneName,
    required String method,
    required Map<String, int> offsets,
    AsrMadhab asrMadhab = AsrMadhab.standard,
    HighLatitudeRule highLatitudeRule = HighLatitudeRule.middle_of_the_night,
  }) {
    final today = DateUtils.dateOnly(clock());
    Map<String, DateTime> on(DateTime day) => {
      'subuh': day.add(const Duration(hours: 4, minutes: 30)),
      'dzuhur': day.add(const Duration(hours: 12)),
      'ashar': day.add(const Duration(hours: 15)),
      'magrib': day.add(const Duration(hours: 18)),
      'isya': day.add(const Duration(hours: 19)),
    };
    return PrayerTimesStateEntity(
      todayTimes: on(today),
      tomorrowTimes: on(today.add(const Duration(days: 1))),
    );
  }
}
