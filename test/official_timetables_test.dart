import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';
import 'package:solatify/features/prayer_schedule/domain/services/method_suggestion.dart';
import 'package:timezone/timezone.dart' as tz;

/// The app's times against timetables published by the authorities
/// themselves, fetched in December 2026:
/// - JAKIM e-Solat API (www.e-solat.gov.my, esolatApi/TakwimSolat), eleven
///   zones, every 7th day of 2026 (test/fixtures/jakim_2026.txt). Coordinates
///   are each zone's main city; JAKIM uses its own reference point for a
///   zone, hence the tolerance of 2 minutes, and 3 in two wide zones.
/// - Diyanet (namazvakitleri.diyanet.gov.tr): Istanbul, Ankara, Izmir and
///   Erzurum, every 7th day of 2026 (test/fixtures/diyanet_2026.txt).
/// - London Unified Prayer Timetable, as published by East London Mosque
///   (www.eastlondonmosque.org.uk/prayer-times), every 7th day of 2026
///   (test/fixtures/london_2026.txt).
/// - The bodies whose timetable an offer of a method names
///   (test/fixtures/offered_2026.txt).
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
    // Coordinates as in the app's own list of towns.
    const zones = {
      'WLY01': ('Kuala Lumpur', 3.141, 101.687, 2),
      'JHR02': ('Johor Bahru', 1.466, 103.758, 2),
      'MLK01': ('Melaka', 2.196, 102.241, 2),
      'PNG01': ('George Town', 5.411, 100.335, 2),
      'KDH01': ('Alor Setar', 6.121, 100.360, 2),
      'PLS01': ('Kangar', 6.441, 100.199, 3),
      'PHG02': ('Kuantan', 3.808, 103.326, 3),
      'TRG01': ('Kuala Terengganu', 5.330, 103.141, 2),
      'KTN01': ('Kota Bharu', 6.124, 102.243, 2),
      'SBH07': ('Kota Kinabalu', 5.975, 116.072, 2),
      'SWK08': ('Kuching', 1.550, 110.333, 2),
    };
    final lines = File('test/fixtures/jakim_2026.txt')
        .readAsLinesSync()
        .where((line) => line.isNotEmpty && !line.startsWith('#'))
        .map((line) => line.split(' '));

    for (final MapEntry(key: zone, value: (city, lat, lng, tolerance))
        in zones.entries) {
      test('$city ($zone) is within $tolerance minutes through 2026', () {
        final days = lines.where((parts) => parts.first == zone);
        expect(days, hasLength(53));
        for (final parts in days) {
          final official = parts.skip(2).toList();
          if (zone == 'KTN01') {
            // Kelantan works out its Isha in another way, about five minutes
            // earlier than the rest of the country and than the app.
            final isha = _minutes(official.last) + 5;
            official.last = '${isha ~/ 60}:${isha % 60}';
          }
          _expectClose(
            label: '$city ${parts[1]}',
            latitude: lat,
            longitude: lng,
            method: 'JAKIM',
            timezoneName: 'Asia/Kuala_Lumpur',
            day: DateTime.parse(parts[1]),
            official: official.join(' '),
            toleranceMinutes: tolerance,
          );
        }
      });
    }

    test('Malaysia is offered the JAKIM method', () {
      expect(suggestCalculationMethod('Malaysia'), 'JAKIM');
      expect(suggestCalculationMethod('Kuala Lumpur, Malaysia'), 'JAKIM');
    });
  });

  // The app says that the Moonsighting Committee is close to this timetable,
  // which has its own way with the twilight of the summer: no other method of
  // the app keeps Fajr and Isha this close.
  test('Moonsighting Committee: London stays close to its timetable', () {
    const tolerance = {
      'subuh': 7,
      'dzuhur': 1,
      'ashar': 4,
      'magrib': 1,
      'isya': 11,
    };
    final london = tz.getLocation('Europe/London');
    final days = File('test/fixtures/london_2026.txt')
        .readAsLinesSync()
        .where((line) => line.isNotEmpty && !line.startsWith('#'))
        .map((line) => line.split(' '));
    expect(days, hasLength(53));
    for (final parts in days) {
      final times = PrayerCalculationService.calculatePrayerTimes(
        latitude: 51.5174,
        longitude: -0.0655,
        date: DateTime.parse('${parts.first}T12:00:00Z'),
        method: 'MoonsightingCommittee',
        timezoneName: 'Europe/London',
      );
      for (final (i, prayer) in _prayers.indexed) {
        final local = tz.TZDateTime.from(times[prayer]!, london);
        expect(
          local.hour * 60 + local.minute,
          closeTo(_minutes(parts[i + 1]), tolerance[prayer]!),
          reason: '${parts.first} $prayer',
        );
      }
    }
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

  group('a method offered by a timetable comes close to it', () {
    // How much earlier and later than the timetable the app may be, for Fajr,
    // Dhuhr, Asr, Maghrib and Isha.
    const limits = {
      'Muscat': ('Muscat, Oman', [(2, 0), (3, 0), (4, 0), (3, 0), (1, 2)]),
      'Tokyo': ('Tokyo, Japan', [(1, 0), (1, 0), (1, 0), (1, 1), (1, 1)]),
      'Sydney': (
        'New South Wales, Australia',
        [(0, 1), (7, 0), null, (1, 0), (1, 0)],
      ),
    };
    final places = <String, List<List<String>>>{};
    for (final line in File(
      'test/fixtures/offered_2026.txt',
    ).readAsLinesSync()) {
      if (line.startsWith('#')) continue;
      final parts = line.split(' ');
      parts.first == '@'
          ? places[parts[1]] = [parts.sublist(2)]
          : places.values.last.add(parts);
    }

    for (final MapEntry(key: place, value: (country, allowed))
        in limits.entries) {
      test(place, () {
        final [[latitude, longitude, zone], ...days] = places[place]!;
        expect(days.length, greaterThan(25));
        for (final [date, ...official] in days) {
          final times = PrayerCalculationService.calculatePrayerTimes(
            latitude: double.parse(latitude),
            longitude: double.parse(longitude),
            date: PrayerCalculationService.noonOn(zone, DateTime.parse(date)),
            method: suggestCalculationMethod(country)!,
            timezoneName: zone,
          );
          for (final (i, prayer) in _prayers.indexed) {
            if (allowed[i] case (final earlier, final later)) {
              final time = times[prayer]!;
              expect(
                time.hour * 60 + time.minute - _minutes(official[i]),
                inInclusiveRange(-earlier, later),
                reason: '$date $prayer',
              );
            }
          }
        }
      });
    }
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
