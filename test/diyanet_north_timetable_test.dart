import 'dart:io';

import 'package:adhan/adhan.dart' show HighLatitudeRule;
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';
import 'package:solatify/features/prayer_schedule/domain/services/diyanet_timetable.dart';
import 'package:timezone/timezone.dart' as tz;

const _prayers = ['subuh', 'terbit', 'dzuhur', 'ashar', 'magrib', 'isya'];

typedef _Place = ({
  String name,
  double latitude,
  double longitude,
  String zone,
  Map<DateTime, List<int>> days,
});

/// Diyanet's own timetables, see the head of the file.
List<_Place> _timetables() {
  final places = <_Place>[];
  for (final line in File('test/fixtures/diyanet_2027.txt').readAsLinesSync()) {
    if (line.isEmpty || line.startsWith('#')) continue;
    final parts = line.split(' ');
    if (parts.first == '@') {
      places.add((
        name: parts[1],
        latitude: double.parse(parts[2]),
        longitude: double.parse(parts[3]),
        zone: parts[4],
        days: {},
      ));
    } else {
      places.last.days[DateTime.parse(parts.first)] = [
        for (final time in parts.skip(1))
          int.parse(time.substring(0, 2)) * 60 + int.parse(time.substring(3)),
      ];
    }
  }
  return places;
}

/// Everything the app shows for a day in the city, with the sunrise.
Map<String, DateTime> _timesOn(
  DateTime day, {
  required double latitude,
  required double longitude,
  required String zone,
  AsrMadhab? asrMadhab,
  HighLatitudeRule? rule,
  Map<String, int>? offsets,
}) {
  final date = PrayerCalculationService.noonOn(zone, day);
  return {
    ...PrayerCalculationService.calculatePrayerTimes(
      latitude: latitude,
      longitude: longitude,
      date: date,
      method: 'Turkey',
      timezoneName: zone,
      asrMadhab: asrMadhab,
      highLatitudeRule: rule,
      offsets: offsets,
    ),
    'terbit': PrayerCalculationService.calculateSunrise(
      latitude: latitude,
      longitude: longitude,
      date: date,
      method: 'Turkey',
      timezoneName: zone,
      highLatitudeRule: rule,
    ),
  };
}

Map<String, DateTime> _tromso(
  DateTime day, {
  AsrMadhab? asrMadhab,
  HighLatitudeRule? rule,
  Map<String, int>? offsets,
}) => _timesOn(
  day,
  latitude: 69.6492,
  longitude: 18.9553,
  zone: 'Europe/Oslo',
  asrMadhab: asrMadhab,
  rule: rule,
  offsets: offsets,
);

void main() {
  /// Minutes that the app is later than the timetable, by prayer.
  Map<String, List<int>> differences(_Place place) {
    final result = {for (final key in _prayers) key: <int>[]};
    for (final MapEntry(key: day, value: official) in place.days.entries) {
      final times = _timesOn(
        day,
        latitude: place.latitude,
        longitude: place.longitude,
        zone: place.zone,
      );
      for (final (i, key) in _prayers.indexed) {
        final time = times[key]!;
        final apart = time.hour * 60 + time.minute - official[i];
        result[key]!.add((apart + 720) % 1440 - 720);
      }
    }
    return result;
  }

  final places = _timetables();

  group('Diyanet north of 44.4 degrees', () {
    for (final place in places.where(
      (place) => DiyanetTimetable.covers(place.latitude),
    )) {
      test('${place.name}: every week of 2027 as in the timetable', () {
        expect(place.days, hasLength(53));
        // Svalbard: the times move by 10 minutes a day there.
        final svalbard = place.name == 'Longyearbyen';
        for (final MapEntry(key: prayer, value: minutes) in differences(
          place,
        ).entries) {
          final tolerance = switch (prayer) {
            _ when svalbard => 8,
            'subuh' || 'isya' => 3,
            _ => 2,
          };
          expect(
            minutes,
            everyElement(inInclusiveRange(-tolerance, tolerance)),
            reason: prayer,
          );
        }
      });
    }
  });

  group('Diyanet south of 44.4 degrees', () {
    for (final place in places.where(
      (place) => !DiyanetTimetable.covers(place.latitude),
    )) {
      test('${place.name}: Isha has the angle of the country', () {
        expect(place.days, hasLength(14));
        for (final MapEntry(key: prayer, value: minutes) in differences(
          place,
        ).entries) {
          final tolerance = prayer == 'ashar' ? 3 : 2;
          expect(
            minutes,
            everyElement(inInclusiveRange(-tolerance, tolerance)),
            reason: prayer,
          );
        }
      });
    }
  });

  test('days without sunrise or sunset have times that follow each other', () {
    for (final day in [DateTime(2027, 6, 21), DateTime(2027, 12, 21)]) {
      final times = _tromso(day);
      expect(times, hasLength(6));
      for (var i = 1; i < _prayers.length; i++) {
        expect(
          times[_prayers[i]]!.isBefore(times[_prayers[i - 1]]!),
          isFalse,
          reason: '$day ${_prayers[i]}',
        );
      }
      expect(times['subuh']!.day, 21);
      expect(times['isya']!.day, 21);
    }
  });

  test('other methods still have no times on such a day', () {
    expect(
      () => PrayerCalculationService.calculatePrayerTimes(
        latitude: 69.6492,
        longitude: 18.9553,
        date: PrayerCalculationService.noonOn(
          'Europe/Oslo',
          DateTime(2027, 6, 21),
        ),
        method: 'MWL',
        timezoneName: 'Europe/Oslo',
      ),
      throwsA(isA<SunDoesNotRiseOrSet>()),
    );
  });

  test('the high-latitude rule from the settings changes nothing', () {
    final day = DateTime(2027, 5, 25);
    final expected = _tromso(day);
    for (final rule in HighLatitudeRule.values) {
      expect(_tromso(day, rule: rule), expected);
    }
    expect(
      PrayerCalculationService.hasOwnHighLatitudeRule('Turkey', 69.6),
      isTrue,
    );
    expect(
      PrayerCalculationService.hasOwnHighLatitudeRule('Turkey', 41),
      isFalse,
    );
    expect(
      PrayerCalculationService.hasOwnHighLatitudeRule('MWL', 69.6),
      isFalse,
    );
  });

  test('corrections and the Hanafi Asr still count', () {
    final day = DateTime(2027, 4, 10);
    final plain = _tromso(day);
    final corrected = _tromso(day, offsets: {'isya': 12, 'subuh': -3});
    expect(
      corrected['isya']!.difference(plain['isya']!),
      const Duration(minutes: 12),
    );
    expect(
      corrected['subuh']!.difference(plain['subuh']!),
      const Duration(minutes: -3),
    );
    expect(corrected['magrib'], plain['magrib']);

    final hanafi = _tromso(day, asrMadhab: AsrMadhab.hanafi);
    expect(
      hanafi['ashar']!.difference(plain['ashar']!).inMinutes,
      inInclusiveRange(40, 90),
    );
    expect(hanafi['isya'], plain['isya']);
  });

  test('a place beyond the 180th meridian gets the times of its own day', () {
    // Uelen in Chukotka, 66.2 N 169.8 W, on the clock of Kamchatka (UTC+12).
    for (var n = 0; n < 365; n += 5) {
      final day = DateTime(2027, 1, 1 + n);
      final times = _timesOn(
        day,
        latitude: 66.16,
        longitude: -169.81,
        zone: 'Asia/Anadyr',
      );
      final noon = tz.TZDateTime.from(
        times['dzuhur']!,
        tz.getLocation('Asia/Anadyr'),
      );
      expect((noon.day, noon.month), (day.day, day.month));
    }
  });

  test('the times are there up to the last town, and beyond it none', () {
    for (final latitude in [DiyanetTimetable.northFrom, 60.0, 78.2, 80.0]) {
      final timetable = DiyanetTimetable(
        latitude: latitude,
        longitude: 15,
        year: 2028,
      );
      for (var n = 0; n < 366; n++) {
        final times = timetable.on(DateTime.utc(2028, 1, 1 + n));
        expect(times.fajr, lessThan(times.sunrise), reason: '$latitude $n');
        expect(times.sunrise, lessThan(times.dhuhr));
        expect(times.dhuhr, lessThanOrEqualTo(times.asr));
        expect(times.asr, lessThan(times.maghrib));
        expect(times.maghrib, lessThan(times.isha));
      }
    }
    expect(DiyanetTimetable.covers(80.1), isFalse);
    expect(DiyanetTimetable.covers(-60), isFalse);
  });
}
