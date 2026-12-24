import 'dart:io';

import 'package:adhan/adhan.dart' show HighLatitudeRule;
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';

const _columns = ['subuh', 'terbit', 'dzuhur', 'ashar', 'magrib', 'isya'];

int _minutes(String hhmm) {
  final [hour, minute] = hhmm.split(':');
  return int.parse(hour) * 60 + int.parse(minute);
}

/// The five times and sunrise, with the method's own rule for short nights.
Map<String, DateTime> _day(
  String method,
  (double, double, String) place,
  DateTime day, {
  HighLatitudeRule? rule,
}) {
  final (latitude, longitude, zone) = place;
  final date = PrayerCalculationService.noonOn(zone, day);
  return {
    ...PrayerCalculationService.calculatePrayerTimes(
      latitude: latitude,
      longitude: longitude,
      date: date,
      method: method,
      timezoneName: zone,
      highLatitudeRule: rule,
    ),
    'terbit': PrayerCalculationService.calculateSunrise(
      latitude: latitude,
      longitude: longitude,
      date: date,
      method: method,
      timezoneName: zone,
    ),
  };
}

/// Methods written after a country's own published timetable.
void main() {
  group('a country method is as good as its timetable', () {
    // The most minutes the app may be off, in the order of the columns. The
    // Muftiyat of Kyrgyzstan calculates in a slightly different way through
    // the seasons.
    const limits = {
      'Kazakhstan': [1, 1, 1, 1, 1, 1],
      'Kyrgyzstan': [1, 1, 1, 2, 2, 2],
      'Tunisia': [1, 1, 1, 2, 1, 1],
      'Uzbekistan': [1, 1, 1, 1, 1, 1],
    };
    final places = <String, (String, (double, double, String))>{};
    final days = <String, List<List<String>>>{};
    for (final line in File(
      'test/fixtures/country_timetables_2026.txt',
    ).readAsLinesSync()) {
      if (line.startsWith('#')) continue;
      final parts = line.split(' ');
      if (parts.first == '@') {
        final [_, name, method, latitude, longitude, zone] = parts;
        places[name] = (
          method,
          (double.parse(latitude), double.parse(longitude), zone),
        );
      } else {
        days.putIfAbsent(places.keys.last, () => []).add(parts);
      }
    }

    for (final MapEntry(key: name, value: (method, place)) in places.entries) {
      test('$name, $method', () {
        expect(days[name]!.length, greaterThan(12));
        for (final [date, ...published] in days[name]!) {
          final times = _day(method, place, DateTime.parse(date));
          for (final (i, column) in _columns.indexed) {
            if (published[i] == '-') continue;
            final time = times[column]!;
            // Around midnight one of the two can be on the next day.
            final late =
                (time.hour * 60 + time.minute - _minutes(published[i]) + 720) %
                    1440 -
                720;
            expect(
              late.abs(),
              lessThanOrEqualTo(limits[method]![i]),
              reason: '$date $column: $time against ${published[i]}',
            );
          }
        }
      });
    }
  });

  test('Algeria: 18 and 17 degrees, Maghrib three minutes after sunset', () {
    const algiers = (36.7538, 3.0588, 'Africa/Algiers');
    for (var month = 1; month <= 12; month++) {
      final day = DateTime(2026, month, 15);
      final times = _day('Algeria', algiers, day);
      final angles = _day('MWL', algiers, day);
      int later(String prayer) =>
          times[prayer]!.difference(angles[prayer]!).inMinutes;

      // The Muslim World League has the same angles; it adds a minute to
      // Dhuhr and rounds to the nearest minute.
      expect(later('subuh'), inInclusiveRange(0, 1), reason: '$day');
      expect(later('dzuhur'), inInclusiveRange(-1, 0), reason: '$day');
      expect(later('ashar'), inInclusiveRange(0, 1), reason: '$day');
      expect(later('magrib'), inInclusiveRange(3, 4), reason: '$day');
      expect(later('isya'), inInclusiveRange(0, 1), reason: '$day');
    }
  });

  test('Kazakhstan: the margin grows from three to five minutes at 48', () {
    PrayerMethodStandard at(double latitude) =>
        PrayerCalculationService.standardFor('Kazakhstan', latitude: latitude);
    expect(at(47.97), PrayerMethodStandard.kazakhstanSouth);
    expect(at(48), PrayerMethodStandard.kazakhstanNorth);
  });

  test('a rule or an Asr the user chose is kept', () {
    const astana = (51.1282, 71.4307, 'Asia/Almaty');
    final june = DateTime(2026, 6, 21);
    final own = _day('Kazakhstan', astana, june);
    final middle = _day(
      'Kazakhstan',
      astana,
      june,
      rule: HighLatitudeRule.middle_of_the_night,
    );
    expect(
      own['subuh']!.difference(middle['subuh']!).inMinutes,
      greaterThan(60),
    );

    final standardAsr = PrayerCalculationService.calculatePrayerTimes(
      latitude: astana.$1,
      longitude: astana.$2,
      date: PrayerCalculationService.noonOn(astana.$3, june),
      method: 'Kazakhstan',
      timezoneName: astana.$3,
      asrMadhab: AsrMadhab.standard,
    )['ashar']!;
    expect(own['ashar']!.difference(standardAsr).inMinutes, greaterThan(60));
  });
}
