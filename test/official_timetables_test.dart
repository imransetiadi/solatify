import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';
import 'package:solatify/features/prayer_schedule/domain/services/method_suggestion.dart';
import 'package:timezone/timezone.dart' as tz;

/// The app's times against timetables published by the authorities
/// themselves, fetched on 2026-12-20:
/// - JAKIM e-Solat API (www.e-solat.gov.my, esolatApi/TakwimSolat), zones
///   WLY01, JHR02, PNG01, SBH07, SWK08. Coordinates are each zone's main
///   city; JAKIM uses its own zone reference point, hence the 2-minute
///   tolerance.
/// - Diyanet (namazvakitleri.diyanet.gov.tr): Istanbul, Ankara, Izmir and
///   Erzurum, every 7th day of 2026 (test/fixtures/diyanet_2026.txt).
/// - MUIS, Singapore: the whole 2026 timetable from data.gov.sg
///   (test/fixtures/muis_2026.txt).
const _prayers = ['subuh', 'dzuhur', 'ashar', 'magrib', 'isya'];

int _minutes(String hhmm) {
  final parts = hhmm.split(':');
  return int.parse(parts[0]) * 60 + int.parse(parts[1]);
}

void _expectClose({
  required String label,
  required double latitude,
  required double longitude,
  required String method,
  required String timezoneName,
  required DateTime day,
  required String official, // subuh dzuhur ashar magrib isya
  required int toleranceMinutes,
  void Function(int difference)? onDifference,
}) {
  final times = PrayerCalculationService.calculatePrayerTimes(
    latitude: latitude,
    longitude: longitude,
    // Midday in the city, so the city date is [day].
    date: DateTime.utc(day.year, day.month, day.day, 4),
    method: method,
    timezoneName: timezoneName,
  );
  final location = tz.getLocation(timezoneName);
  final expected = official.split(' ').map(_minutes).toList();
  for (var i = 0; i < _prayers.length; i++) {
    final local = tz.TZDateTime.from(times[_prayers[i]]!, location);
    final ours = local.hour * 60 + local.minute;
    onDifference?.call(expected[i] - ours);
    expect(
      (ours - expected[i]).abs(),
      lessThanOrEqualTo(toleranceMinutes),
      reason: '$label ${_prayers[i]}: app $ours, official ${expected[i]}',
    );
  }
}

void main() {
  group('JAKIM (Malaysia)', () {
    const zones = {
      'Kuala Lumpur (WLY01)': (
        3.1390,
        101.6869,
        {
          '2026-03-21': '06:10 13:23 16:29 19:26 20:34',
          '2026-06-21': '05:52 13:18 16:44 19:27 20:43',
          '2026-12-20': '06:00 13:13 16:36 19:11 20:25',
        },
      ),
      'Johor Bahru (JHR02)': (
        1.4927,
        103.7414,
        {
          '2026-03-21': '06:02 13:15 16:17 19:17 20:26',
          '2026-06-21': '05:46 13:09 16:34 19:15 20:30',
          '2026-12-20': '05:48 13:05 16:29 19:05 20:20',
        },
      ),
      'George Town (PNG01)': (
        5.4141,
        100.3288,
        {
          '2026-03-21': '06:15 13:28 16:36 19:30 20:39',
          '2026-06-21': '05:53 13:23 16:49 19:35 20:51',
          '2026-12-20': '06:08 13:18 16:40 19:12 20:27',
        },
      ),
      'Kota Kinabalu (SBH07)': (
        5.9804,
        116.0735,
        {
          '2026-03-21': '05:11 12:25 15:33 18:27 19:36',
          '2026-06-21': '04:49 12:20 15:46 18:32 19:48',
          '2026-12-20': '05:06 12:15 15:36 18:08 19:23',
        },
      ),
      'Kuching (SWK08)': (
        1.5535,
        110.3593,
        {
          '2026-03-21': '05:37 12:50 15:52 18:52 20:01',
          '2026-06-21': '05:21 12:44 16:10 18:50 20:05',
          '2026-12-20': '05:23 12:40 16:04 18:39 19:54',
        },
      ),
    };

    for (final zone in zones.entries) {
      test('${zone.key} is within 2 minutes of e-Solat', () {
        final (lat, lng, days) = zone.value;
        for (final day in days.entries) {
          _expectClose(
            label: '${zone.key} ${day.key}',
            latitude: lat,
            longitude: lng,
            method: 'JAKIM',
            timezoneName: 'Asia/Kuala_Lumpur',
            day: DateTime.parse(day.key),
            official: day.value,
            toleranceMinutes: 2,
          );
        }
      });
    }

    test('Malaysia is offered the JAKIM method', () {
      expect(suggestCalculationMethod('Malaysia'), 'JAKIM');
      expect(suggestCalculationMethod('Kuala Lumpur, Malaysia'), 'JAKIM');
    });
  });

  test('Diyanet: Istanbul is within 1 minute of the official times', () {
    _expectClose(
      label: 'Istanbul 2026-12-20',
      latitude: 41.0082,
      longitude: 28.9784,
      method: 'Turkey',
      timezoneName: 'Europe/Istanbul',
      day: DateTime(2026, 12, 20),
      official: '06:45 13:06 15:25 17:45 19:12',
      toleranceMinutes: 1,
    );
  });

  test('MUIS: every day of 2026 in Singapore is within 2 minutes', () {
    final lines = File('test/fixtures/muis_2026.txt').readAsLinesSync().where(
      (line) => line.isNotEmpty && !line.startsWith('#'),
    );
    var withinOne = 0;
    var checks = 0;
    for (final line in lines) {
      final parts = line.split(' ');
      final day = DateTime.parse(parts.first);
      _expectClose(
        label: 'Singapore ${parts.first}',
        latitude: 1.3521,
        longitude: 103.8198,
        method: 'Singapore',
        timezoneName: 'Asia/Singapore',
        day: day,
        official: parts.skip(1).join(' '),
        toleranceMinutes: 2,
        onDifference: (difference) {
          checks++;
          if (difference.abs() <= 1) withinOne++;
        },
      );
    }
    expect(checks, 365 * 5);
    // Nearly always within a minute; the rare 2s are rounding.
    expect(withinOne / checks, greaterThan(0.98));
  });

  test('Diyanet: four Turkish cities through 2026 are within 2 minutes', () {
    const cities = {
      'istanbul': (41.0082, 28.9784),
      'ankara': (39.9334, 32.8597),
      'izmir': (38.4237, 27.1428),
      'erzurum': (39.9043, 41.2679),
    };
    final lines = File('test/fixtures/diyanet_2026.txt')
        .readAsLinesSync()
        .where((line) => line.isNotEmpty && !line.startsWith('#'));
    var withinOne = 0;
    var checks = 0;
    for (final line in lines) {
      final parts = line.split(' ');
      final (lat, lng) = cities[parts[0]]!;
      _expectClose(
        label: '${parts[0]} ${parts[1]}',
        latitude: lat,
        longitude: lng,
        method: 'Turkey',
        timezoneName: 'Europe/Istanbul',
        day: DateTime.parse(parts[1]),
        official: parts.skip(2).join(' '),
        toleranceMinutes: 2,
        onDifference: (difference) {
          checks++;
          if (difference.abs() <= 1) withinOne++;
        },
      );
    }
    expect(checks, 4 * 53 * 5);
    // Asr, Maghrib and Isha drift about a minute each way with the season
    // (Diyanet's own solar tables); Fajr and Dhuhr are nearly exact.
    expect(withinOne / checks, greaterThan(0.9));
  });
}
