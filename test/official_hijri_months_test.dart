import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_correction.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_months.dart';
import 'package:solatify/features/hijri_calendar/presentation/screens/hijri_calendar_screen.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

/// The first days of the months that e-Solat of JAKIM gives, from the year and
/// month in the key on. The calendar that MUIS published for 2026 has the same.
const _malaysia = {
  (1443, 8): [
    '2022-03-04',
    '2022-04-03',
    '2022-05-02',
    '2022-06-01',
    '2022-07-01',
  ],
  (1444, 1): [
    '2022-07-30',
    '2022-08-29',
    '2022-09-28',
    '2022-10-27',
    '2022-11-26',
    '2022-12-25',
    '2023-01-23',
    '2023-02-22',
    '2023-03-23',
    '2023-04-22',
    '2023-05-21',
    '2023-06-20',
  ],
  (1445, 1): [
    '2023-07-19',
    '2023-08-18',
    '2023-09-17',
    '2023-10-16',
    '2023-11-15',
    '2023-12-14',
    '2024-01-13',
    '2024-02-11',
    '2024-03-12',
    '2024-04-10',
    '2024-05-10',
    '2024-06-08',
  ],
  (1446, 1): [
    '2024-07-07',
    '2024-08-06',
    '2024-09-05',
    '2024-10-04',
    '2024-11-03',
    '2024-12-03',
    '2025-01-01',
    '2025-01-31',
    '2025-03-02',
    '2025-03-31',
    '2025-04-29',
    '2025-05-29',
  ],
  (1447, 1): [
    '2025-06-27',
    '2025-07-26',
    '2025-08-25',
    '2025-09-23',
    '2025-10-23',
    '2025-11-22',
    '2025-12-22',
    '2026-01-20',
    '2026-02-19',
    '2026-03-21',
    '2026-04-19',
    '2026-05-18',
  ],
  (1448, 1): [
    '2026-06-17',
    '2026-07-16',
    '2026-08-14',
    '2026-09-13',
    '2026-10-12',
    '2026-11-11',
    '2026-12-11',
    '2027-01-10',
    '2027-02-08',
    '2027-03-10',
    '2027-04-09',
    '2027-05-08',
  ],
  (1449, 1): [
    '2027-06-06',
    '2027-07-06',
    '2027-08-04',
    '2027-09-02',
    '2027-10-02',
    '2027-10-31',
    '2027-11-30',
    '2027-12-29',
  ],
};

/// The same for Indonesia, from the calendars of the Ministry of Religious
/// Affairs for 2026 and 2027.
const _indonesia = {
  (1447, 7): [
    '2025-12-21',
    '2026-01-20',
    '2026-02-19',
    '2026-03-21',
    '2026-04-19',
    '2026-05-18',
  ],
  (1448, 1): [
    '2026-06-16',
    '2026-07-16',
    '2026-08-14',
    '2026-09-13',
    '2026-10-12',
    '2026-11-11',
    '2026-12-10',
    '2027-01-09',
    '2027-02-08',
    '2027-03-10',
    '2027-04-08',
    '2027-05-08',
  ],
  (1449, 1): [
    '2027-06-06',
    '2027-07-06',
    '2027-08-04',
    '2027-09-02',
    '2027-10-02',
    '2027-10-31',
    '2027-11-30',
    '2027-12-29',
  ],
};

/// What Indonesia's government announced in the years before: 1 Ramadan,
/// 1 Shawwal and 1 Dhu al-Hijjah.
const _announcedInIndonesia = {
  1443: ['2022-04-03', '2022-05-02', '2022-07-01'],
  1444: ['2023-03-23', '2023-04-22', '2023-06-20'],
  1445: ['2024-03-12', '2024-04-10', '2024-06-08'],
  1446: ['2025-03-01', '2025-03-31', '2025-05-28'],
};

String _iso(DateTime day) => day.toIso8601String().split('T').first;

void _expectPublished(
  HijriMonths months,
  Map<(int, int), List<String>> published,
) {
  for (final MapEntry(key: (year, first), value: days) in published.entries) {
    for (final (i, day) in days.indexed) {
      final month = first + i;
      expect(
        _iso(months.firstDayOf(year, month)),
        day,
        reason: '$months $month/$year',
      );
      final hijri = months.dateOf(DateTime.parse(day));
      expect((hijri.hYear, hijri.hMonth, hijri.hDay), (year, month, 1));
    }
  }
}

void main() {
  test('Malaysia and Singapore as published', () {
    _expectPublished(HijriMonths.malaysiaSingapore, _malaysia);
  });

  test('Indonesia as published', () {
    _expectPublished(HijriMonths.indonesia, _indonesia);
    for (final MapEntry(key: year, value: days)
        in _announcedInIndonesia.entries) {
      expect([
        for (final month in [9, 10, 12])
          _iso(HijriMonths.indonesia.firstDayOf(year, month)),
      ], days);
    }
  });

  test('every day has one date, also where Umm al-Qura takes over', () {
    for (final months in HijriMonths.values) {
      final hijri = HijriCorrection(months: months);
      var (year, month, day) = (0, 0, 0);
      for (
        var date = DateTime(2021, 12);
        date.isBefore(DateTime(2077, 11, 16));
        date = DateTime(date.year, date.month, date.day + 1)
      ) {
        final now = hijri.dateOf(date);
        if (year != 0) {
          final next = now.hDay == 1
              ? (month == 12 ? (year + 1, 1, 1) : (year, month + 1, 1))
              : (year, month, day + 1);
          expect((now.hYear, now.hMonth, now.hDay), next, reason: '$date');
          if (now.hDay == 1) expect(day, months.lengthOf(year, month));
        }
        (year, month, day) = (now.hYear, now.hMonth, now.hDay);
        expect(hijri.civilDateOf(year, month, day), date);
      }
    }
  });

  test('the adjustment and the length of Ramadan go on top', () {
    const later = HijriCorrection(days: 1, months: HijriMonths.indonesia);
    expect(later.civilDateOf(1448, 9, 1), DateTime(2027, 2, 9));
    expect(later.dateOf(DateTime(2027, 2, 9)).hDay, 1);

    // The table gives Ramadan 1448 30 days in Indonesia.
    const shorter = HijriCorrection(
      ramadanLengths: {1448: 29},
      months: HijriMonths.indonesia,
    );
    expect(shorter.civilDateOf(1448, 10, 1), DateTime(2027, 3, 9));
    expect(shorter.dateOf(DateTime(2027, 3, 9)).hMonth, 10);
    expect(shorter.civilDateOf(1449, 1, 1), DateTime(2027, 6, 6));
  });

  test('an unknown calendar in the settings is Umm al-Qura', () {
    expect(HijriMonths.fromKey(null), HijriMonths.ummAlQura);
    expect(HijriMonths.fromKey('mars'), HijriMonths.ummAlQura);
    for (final months in HijriMonths.values) {
      expect(HijriMonths.fromKey(months.key), months);
    }
  });

  test('the shown texts name the calendar', () {
    for (final l in const [
      AppLocalizations(Locale('id')),
      AppLocalizations(Locale('en')),
    ]) {
      for (final months in HijriMonths.values) {
        final isUmmAlQura = months == HijriMonths.ummAlQura;
        for (final text in [
          l.hijriAdjustmentNote(months),
          l.hijriCalendarNote(0, months),
          l.hijriCalendarNote(1, months),
          l.hijriDatesNote(months),
        ]) {
          expect(text.contains('Umm al-Qura'), isUmmAlQura, reason: text);
        }
      }
    }
  });

  testWidgets('picking a calendar moves the dates and drops the adjustment', (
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
    final settings = container.read(settingsProvider.notifier);
    await settings.updateHijriDayAdjustment(1);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: HijriCalendarScreen()),
      ),
    );
    await tester.pump();

    await settings.updateHijriMonths(HijriMonths.malaysiaSingapore);
    await tester.pump();
    expect(
      find.text(
        'Tanggal mengikuti kalender Malaysia dan Singapura dan bisa berbeda 1 '
        'hari dari penetapan resmi pemerintah. Ubah di Pengaturan, '
        'Penyesuaian Tanggal Hijriah.',
      ),
      findsOneWidget,
    );
    expect(
      container.read(settingsProvider).hijri,
      const HijriCorrection(months: HijriMonths.malaysiaSingapore),
    );
    // And after starting again.
    final again = ProviderContainer();
    addTearDown(again.dispose);
    expect(
      again.read(settingsProvider).hijri,
      const HijriCorrection(months: HijriMonths.malaysiaSingapore),
    );
  });
}
