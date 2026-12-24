import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/localization/islamic_content_localizer.dart';
import 'package:solatify/features/hijri_calendar/data/datasources/hijri_calendar_local_data_source.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_correction.dart';
import 'package:solatify/features/hijri_calendar/presentation/hijri_date_label.dart';
import 'package:solatify/features/hijri_calendar/presentation/providers/hijri_calendar_provider.dart';
import 'package:solatify/features/hijri_calendar/presentation/screens/hijri_calendar_screen.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

void main() {
  hijriAdjustmentTests();

  test('labels a calendar day with its Hijri date', () {
    String? label(DateTime day, {int adjustment = 0, bool isEnglish = false}) =>
        hijriLabelOfDay(
          day,
          hijri: HijriCorrection(days: adjustment),
          isEnglish: isEnglish,
        );

    expect(label(DateTime(2026, 2, 18)), '1 Ramadan 1447 H');
    expect(label(DateTime(2026, 2, 18), isEnglish: true), '1 Ramadan 1447 AH');
    // The user's own correction: their Ramadan starts a day later.
    expect(label(DateTime(2026, 2, 18), adjustment: 1), '29 Syaban 1447 H');
    expect(label(DateTime(2026, 2, 19), adjustment: 1), '1 Ramadan 1447 H');
    // Any time of the day gives the same date.
    expect(label(DateTime(2026, 2, 18, 23, 59)), '1 Ramadan 1447 H');
  });

  group('Hijri events', () {
    test('Gregorian dates follow the Umm al-Qura calendar', () {
      final events = buildHijriEvents(DateTime(2026, 3, 1)); // 1447 H
      DateTime dateOf(int year, int month, int day) => events
          .firstWhere(
            (e) =>
                e.hijriYear == year &&
                e.hijriMonth == month &&
                e.hijriDay == day,
          )
          .gregorianDate;

      expect(dateOf(1447, 9, 1), DateTime(2026, 2, 18)); // Ramadan
      expect(dateOf(1447, 10, 1), DateTime(2026, 3, 20)); // Idul Fitri
      expect(dateOf(1447, 12, 10), DateTime(2026, 5, 27)); // Idul Adha
      expect(dateOf(1448, 1, 1), DateTime(2026, 6, 16)); // 1 Muharram 1448
    });

    test('Arafah and Tasua fall the day before Idul Adha and Asyura', () {
      final events = buildHijriEvents(DateTime(2026, 3, 1));
      DateTime dateOf(int year, int month, int day) => events
          .firstWhere(
            (e) =>
                e.hijriYear == year &&
                e.hijriMonth == month &&
                e.hijriDay == day,
          )
          .gregorianDate;

      expect(dateOf(1447, 12, 9), DateTime(2026, 5, 26));
      expect(
        dateOf(1447, 12, 9).add(const Duration(days: 1)),
        DateTime(2026, 5, 27),
      );
      expect(dateOf(1448, 1, 10).difference(dateOf(1448, 1, 9)).inDays, 1);
    });

    test('the upcoming list never runs out', () {
      // Previously the hard-coded list was empty after July 2027.
      for (final today in [
        DateTime(2026, 11, 7),
        DateTime(2027, 8, 1),
        DateTime(2030, 1, 1),
      ]) {
        final upcoming = upcomingHijriEvents(buildHijriEvents(today), today);
        expect(upcoming, isNotEmpty, reason: '$today');
        expect(upcoming.first.gregorianDate.isBefore(today), isFalse);
      }
    });

    test('next event on 7 Nov 2026 is Isra Miraj 1448', () {
      final today = DateTime(2026, 11, 7);
      final upcoming = upcomingHijriEvents(buildHijriEvents(today), today);

      expect(upcoming.first.hijriMonth, 7);
      expect(upcoming.first.hijriDay, 27);
      expect(upcoming.first.gregorianDate, DateTime(2027, 1, 5));
    });

    test('an event stays listed for its whole day', () {
      final events = buildHijriEvents(DateTime(2026, 5, 1));
      final eidAdhaEvening = DateTime(2026, 5, 27, 21, 30);
      final upcoming = upcomingHijriEvents(events, eidAdhaEvening);

      expect(upcoming.first.gregorianDate, DateTime(2026, 5, 27));
    });

    test('ids are unique across years', () {
      final events = buildHijriEvents(DateTime(2026, 11, 7));
      expect(events.map((e) => e.id).toSet().length, events.length);
    });

    test('every event has an English name and description', () {
      const english = AppLocalizations(Locale('en'));
      for (final event in buildHijriEvents(DateTime(2026, 11, 7))) {
        expect(
          english.tr(event.nameId),
          isNot(event.nameId),
          reason: 'Missing translation: ${event.nameId}',
        );
        expect(
          english.tr(event.description),
          isNot(event.description),
          reason: 'Missing translation: ${event.description}',
        );
      }
    });
  });
}

void hijriAdjustmentTests() {
  group('Hijri day adjustment', () {
    DateTime ramadanStart(int adjustment) =>
        buildHijriEvents(
              DateTime(2026, 3, 1),
              hijri: HijriCorrection(days: adjustment),
            )
            .firstWhere(
              (e) =>
                  e.hijriYear == 1447 && e.hijriMonth == 9 && e.hijriDay == 1,
            )
            .gregorianDate;

    test('shifts every event by the chosen days, month ends included', () {
      expect(ramadanStart(0), DateTime(2026, 2, 18));
      expect(ramadanStart(1), DateTime(2026, 2, 19));
      expect(ramadanStart(-1), DateTime(2026, 2, 17));
      expect(ramadanStart(2), DateTime(2026, 2, 20));
      // Crosses a month boundary correctly: 1 Shawwal is 20 March.
      final shawwal =
          buildHijriEvents(
                DateTime(2026, 3, 1),
                hijri: HijriCorrection(days: -2),
              )
              .firstWhere(
                (e) =>
                    e.hijriYear == 1447 &&
                    e.hijriMonth == 10 &&
                    e.hijriDay == 1,
              )
              .gregorianDate;
      expect(shawwal, DateTime(2026, 3, 18));
    });

    test('out-of-range adjustments are clamped', () {
      expect(ramadanStart(9), ramadanStart(2));
      expect(ramadanStart(-9), ramadanStart(-2));
    });

    testWidgets('the calendar says where to move its dates, and by how much', (
      tester,
    ) async {
      await initializeDateFormatting();
      await Hive.openBox<dynamic>(
        HiveService.settingsBoxName,
        bytes: Uint8List(0),
      );
      addTearDown(Hive.close);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: HijriCalendarScreen()),
        ),
      );
      await tester.pump();
      expect(
        find.text(
          'Tanggal mengikuti kalender Umm al-Qura dan bisa berbeda 1 hari dari '
          'penetapan resmi pemerintah. Ubah di Pengaturan, Penyesuaian '
          'Tanggal Hijriah.',
        ),
        findsOneWidget,
      );

      await container
          .read(settingsProvider.notifier)
          .updateHijriDayAdjustment(1);
      await tester.pump();
      expect(
        find.text(
          'Tanggal mengikuti kalender Umm al-Qura, digeser +1 hari sesuai '
          'pilihanmu di Pengaturan, Penyesuaian Tanggal Hijriah.',
        ),
        findsOneWidget,
      );
    });
  });
}
