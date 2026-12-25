import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/today_provider.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_correction.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/location_entity.dart';
import 'package:solatify/features/prayer_schedule/domain/repositories/location_repository.dart';
import 'package:solatify/features/prayer_schedule/domain/services/schedule_month.dart';
import 'package:solatify/features/prayer_schedule/domain/usecases/update_location.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/month_schedule_picture.dart';
import 'package:solatify/features/prayer_schedule/presentation/month_schedule_table.dart';
import 'package:solatify/features/prayer_schedule/presentation/screens/month_schedule_screen.dart';
import 'package:solatify/features/settings/domain/entities/settings_state.dart';

void main() {
  setUpAll(initializeDateFormatting);

  group('the days of a month', () {
    ScheduleMonth hijri(DateTime day, {int adjustment = 0}) => ScheduleMonth.of(
      day,
      MonthCalendar.hijri,
      hijri: HijriCorrection(days: adjustment),
    );

    test('a calendar month, also in a leap year', () {
      final february = ScheduleMonth.of(
        DateTime(2028, 2, 14, 21, 30),
        MonthCalendar.gregorian,
      );
      expect(february.days.first, DateTime(2028, 2));
      expect(february.days.last, DateTime(2028, 2, 29));
      expect(february.next.days.first, DateTime(2028, 3));
      expect(february.previous.days, hasLength(31));
    });

    test('Ramadan 1448, moved by the correction of the user', () {
      final ramadan = hijri(DateTime(2027, 2, 20));
      expect(ramadan.hijriOf(ramadan.days.first)!.hMonth, 9);
      expect(ramadan.hijriOf(ramadan.days.first)!.hDay, 1);
      expect(ramadan.days.first, DateTime(2027, 2, 8));

      final later = hijri(DateTime(2027, 2, 20), adjustment: 1);
      expect(later.days.first, DateTime(2027, 2, 9));
      expect(later.days, hasLength(ramadan.days.length));
    });

    test('Hijri months follow each other without a gap for five years', () {
      var month = hijri(DateTime(2026, 1, 5));
      for (var i = 0; i < 60; i++) {
        expect(month.days.length, anyOf(29, 30));
        for (final (index, day) in month.days.indexed) {
          expect(month.hijriOf(day)!.hDay, index + 1);
        }
        final next = month.next;
        expect(next.days.first.difference(month.days.last).inHours, 24);
        expect(next.previous.days, month.days);
        month = next;
      }
    });

    test('changing the calendar keeps today in view', () {
      final today = DateTime(2026, 12, 23);
      final december = ScheduleMonth.of(today, MonthCalendar.gregorian);
      final rajab = december.inCalendar(MonthCalendar.hijri, around: today);
      expect(rajab.days, contains(today));
      // Another month: the one that most of it lies in.
      final february = ScheduleMonth.of(
        DateTime(2027, 2),
        MonthCalendar.gregorian,
      );
      final ramadan = february.inCalendar(MonthCalendar.hijri, around: today);
      expect(ramadan.hijriOf(ramadan.days.first)!.hMonth, 9);
    });
  });

  MonthScheduleTable tableOf(
    DateTime day, {
    MonthCalendar calendar = MonthCalendar.gregorian,
    LocationEntity place = _jakarta,
    SettingsState settings = _settings,
    String language = 'id',
  }) => buildMonthScheduleTable(
    uses24Hours: true,
    month: ScheduleMonth.of(day, calendar),
    location: place,
    settings: settings,
    l: AppLocalizations(Locale(language)),
  );

  group('the table', () {
    test('has the same times as the schedule of one day', () {
      final table = tableOf(DateTime(2027, 1, 15));
      expect(table.title, 'Januari 2027');
      expect(table.subtitle, 'Rajab – Syaban 1448 H');
      expect(table.columns, [
        'Tgl',
        'H',
        'Subuh',
        'Terbit',
        'Dzuhur',
        'Ashar',
        'Magrib',
        'Isya',
      ]);
      expect(table.rows, hasLength(31));
      final row = table.rows[14];
      expect(row.date, DateTime(2027, 1, 15));
      final times = PrayerCalculationService.calculatePrayerTimes(
        latitude: _jakarta.latitude,
        longitude: _jakarta.longitude,
        date: PrayerCalculationService.noonOn(
          'Asia/Jakarta',
          DateTime(2027, 1, 15),
        ),
        method: 'Kemenag',
        timezoneName: 'Asia/Jakarta',
        offsets: const {},
      );
      String clock(String key) =>
          '${times[key]!.hour.toString().padLeft(2, '0')}:'
          '${times[key]!.minute.toString().padLeft(2, '0')}';
      expect(row.cells.first, 'Jum 15');
      expect(
        [row.cells[2], ...row.cells.skip(4)],
        [
          for (final key in ['subuh', 'dzuhur', 'ashar', 'magrib', 'isya'])
            clock(key),
        ],
      );
      expect(row.label, startsWith('Jumat, 15 Januari, 7 Syaban 1448 H'));
      expect(row.label, contains('Subuh ${clock('subuh')}'));
    });

    test('Ramadan counts its own days first', () {
      final table = tableOf(
        DateTime(2027, 2, 8),
        calendar: MonthCalendar.hijri,
      );
      expect(table.title, 'Ramadan 1448 H');
      expect(table.subtitle, '8 Februari – 8 Maret 2027');
      expect(table.columns.take(2), ['H', 'Tgl']);
      expect(table.rows.first.cells.take(2), ['1', 'Sen 8/2']);
      expect(table.rows.last.cells.take(2), ['29', 'Sen 8/3']);
    });

    test('says where the times come from and what was changed', () {
      final notes = tableOf(
        DateTime(2027, 1, 15),
        settings: _settings.copyWith(
          asrMadhab: 'hanafi',
          prayerOffsets: const {'subuh': 3},
        ),
      ).notes.join(' ');
      expect(notes, contains('metode Kemenag RI'));
      expect(notes, contains('ikuti jadwal masjid setempat'));
      expect(notes, contains('mazhab Hanafi'));
      expect(notes, contains('Subuh +3'));
      expect(notes, contains('Umm al-Qura'));
    });

    test('in English', () {
      final table = tableOf(
        DateTime(2027, 2, 8),
        calendar: MonthCalendar.hijri,
        language: 'en',
      );
      expect(table.title, 'Ramadan 1448 AH');
      expect(table.subtitle, '8 February – 8 March 2027');
      expect(table.columns[3], 'Sunrise');
      expect(table.rows.first.label, contains('Fajr'));
    });

    test('leaves days without prayer times empty near the poles', () {
      final table = tableOf(
        DateTime(2026, 11, 15),
        place: _tromso,
        settings: _settings.copyWith(calculationMethod: 'MWL'),
      );
      expect(table.rows[9].cells.last, isNot(MonthScheduleTable.noTime));
      expect(
        table.rows[27].cells.skip(2),
        everyElement(MonthScheduleTable.noTime),
      );
      // The sun is too low for Asr some days before it stays away.
      expect(table.rows[24].cells[5], MonthScheduleTable.noTime);
    });

    test('column widths fill the table', () {
      for (final calendar in MonthCalendar.values) {
        final widths = tableOf(
          DateTime(2027, 1, 15),
          calendar: calendar,
        ).columnWidths(400);
        expect(widths, hasLength(8));
        expect(widths.reduce((a, b) => a + b), closeTo(400, 0.001));
      }
    });
  });

  testWidgets('the picture is a PNG that holds the whole month', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final bytes = await drawMonthSchedule(
        table: tableOf(DateTime(2027, 2, 8), calendar: MonthCalendar.hijri),
        heading: 'Jadwal Salat',
      );
      final codec = await ui.instantiateImageCodec(bytes);
      final image = (await codec.getNextFrame()).image;
      expect(image.width, 1240);
      // 30 days of 50 pixels, with the title above and the notes below.
      expect(image.height, greaterThan(1900));
      image.dispose();
    });
  });

  group('on screen', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = Directory.systemTemp.createTempSync('month_schedule');
      Hive.init(tempDir.path);
      final box = await Hive.openBox<dynamic>(HiveService.settingsBoxName);
      await box.put('calculation_method', 'Kemenag');
      await Hive.openBox<dynamic>(HiveService.locationBoxName);
    });

    tearDown(() async {
      await Hive.close();
      tempDir.deleteSync(recursive: true);
    });

    Future<void> open(
      WidgetTester tester, {
      double width = 360,
      double textScale = 1,
      String language = 'id',
      DateTime Function()? clock,
    }) async {
      tester.view.physicalSize = Size(width, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            // Late in the evening in Jakarta.
            clockProvider.overrideWithValue(
              clock ?? () => DateTime.utc(2026, 12, 23, 15),
            ),
            locationProvider.overrideWith(
              (ref) => LocationNotifier(_Place(), UpdateLocation(_Place())),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            locale: Locale(language),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            builder: (context, child) => MediaQuery.withClampedTextScaling(
              minScaleFactor: textScale,
              maxScaleFactor: textScale,
              child: child!,
            ),
            home: const MonthScheduleScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('opens on this month, and today is marked', (tester) async {
      final semantics = tester.ensureSemantics();
      await open(tester);
      expect(find.text('Desember 2026'), findsOneWidget);
      expect(find.text('Rab 23'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('^Hari ini, Rabu, 23 Desember, ')),
        findsOneWidget,
      );
      expect(find.text('Jakarta, Indonesia'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('the arrows and the Hijri months lead to Ramadan', (
      tester,
    ) async {
      await open(tester);
      await tester.tap(find.byTooltip('Bulan berikutnya'));
      await tester.pumpAndSettle();
      expect(find.text('Januari 2027'), findsOneWidget);
      await tester.tap(find.byTooltip('Bulan sebelumnya'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Hijriah'));
      await tester.pumpAndSettle();
      expect(find.text('Rajab 1448 H'), findsOneWidget);
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.byTooltip('Bulan berikutnya'));
        await tester.pumpAndSettle();
      }
      expect(find.text('Ramadan 1448 H'), findsOneWidget);
      expect(find.text('Sen 8/2'), findsOneWidget);
    });

    testWidgets('midnight in the city moves the mark on an open page', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      // Ten minutes before midnight in Jakarta, wherever the phone is.
      var now = DateTime.utc(2026, 12, 23, 16, 50);
      await open(tester, clock: () => now);
      expect(
        find.bySemanticsLabel(RegExp('^Hari ini, Rabu, 23 Desember, ')),
        findsOneWidget,
      );
      now = DateTime.utc(2026, 12, 23, 17, 2);
      await tester.pump(const Duration(minutes: 12));
      expect(
        find.bySemanticsLabel(RegExp('^Hari ini, Kamis, 24 Desember, ')),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel(RegExp('^Hari ini, ')), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('back at this month, the page goes on with the days', (
      tester,
    ) async {
      var now = DateTime.utc(2026, 12, 31, 5);
      Future<void> nextDays(int days) async {
        now = now.add(Duration(days: days));
        await tester.pump(Duration(days: days));
        await tester.pump();
      }

      await open(tester, clock: () => now);
      await tester.tap(find.byTooltip('Bulan berikutnya'));
      await tester.pump();
      await tester.tap(find.byTooltip('Bulan sebelumnya'));
      await tester.pump();
      expect(find.text('Desember 2026'), findsOneWidget);
      await nextDays(1);
      expect(find.text('Januari 2027'), findsOneWidget);

      await tester.tap(find.text('Hijriah'));
      await tester.pump();
      expect(find.text('Rajab 1448 H'), findsOneWidget);
      await nextDays(20);
      expect(find.text('Syaban 1448 H'), findsOneWidget);

      // One that was chosen stays.
      await tester.tap(find.byTooltip('Bulan berikutnya'));
      await tester.pump();
      expect(find.text('Ramadan 1448 H'), findsOneWidget);
      await nextDays(1);
      expect(find.text('Ramadan 1448 H'), findsOneWidget);
    });

    testWidgets('fits a small phone, and scrolls sideways with large text', (
      tester,
    ) async {
      for (final width in [320.0, 360.0, 412.0]) {
        for (final scale in [1.0, 1.3, 2.0]) {
          for (final language in ['id', 'en']) {
            await tester.pumpWidget(const SizedBox());
            await open(
              tester,
              width: width,
              textScale: scale,
              language: language,
            );
            expect(tester.takeException(), isNull, reason: '$width $scale');
          }
        }
      }
    });
  });
}

class _Place implements LocationRepository {
  @override
  Future<LocationEntity> getCachedLocation() async => _jakarta;

  @override
  Future<LocationEntity?> getCurrentLocation() async => _jakarta;

  @override
  Future<void> cacheLocation(LocationEntity location) async {}

  @override
  Future<LocationEntity?> completeName(LocationEntity location) async => null;
}

const _settings = SettingsState(
  themeMode: ThemeMode.light,
  language: 'id',
  calculationMethod: 'Kemenag',
  onboardingCompleted: true,
  prayerOffsets: {},
  adhanNotificationsEnabled: true,
);

const _jakarta = LocationEntity(
  city: 'Jakarta',
  country: 'Indonesia',
  latitude: -6.2088,
  longitude: 106.8456,
  timezoneName: 'Asia/Jakarta',
);

const _tromso = LocationEntity(
  city: 'Tromsø',
  country: 'Norway',
  latitude: 69.6492,
  longitude: 18.9553,
  timezoneName: 'Europe/Oslo',
);
