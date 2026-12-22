import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/features/tracker/domain/prayer_check_window.dart';

void main() {
  DateTime at(int hour, [int minute = 0]) =>
      DateTime(2026, 12, 22, hour, minute);
  final times = {
    'subuh': at(4, 14),
    'dzuhur': at(11, 55),
    'ashar': at(15, 21),
    'magrib': at(18, 9),
    'isya': at(19, 25),
  };
  DateTime? opens(String key, DateTime now, {DateTime? logDate}) =>
      prayerOpensAt(
        prayerKey: key,
        logDate: logDate ?? DateTime(2026, 12, 22),
        todayTimes: times,
        now: now,
      );

  test('a prayer cannot be checked before its time today', () {
    expect(opens('subuh', at(3)), at(4, 14));
    expect(opens('dzuhur', at(6, 34)), at(11, 55));
    expect(opens('magrib', at(17)), at(18, 9));
    expect(opens('subuh', at(4, 14)), isNull);
    expect(opens('dzuhur', at(12)), isNull);
  });

  test('Ashar and Isya open early for travellers who combine prayers', () {
    expect(opens('ashar', at(10)), at(11, 55));
    expect(opens('ashar', at(12)), isNull);
    expect(opens('isya', at(6, 34)), at(18, 9));
    expect(opens('isya', at(18, 10)), isNull);
  });

  test('a Maghrib after midnight cannot be checked before it either', () {
    final late = {
      'subuh': at(3),
      'dzuhur': at(14),
      'ashar': at(19),
      'magrib': DateTime(2026, 12, 23, 0, 51),
      'isya': DateTime(2026, 12, 23, 2),
    };
    for (final key in ['magrib', 'isya']) {
      expect(
        prayerOpensAt(
          prayerKey: key,
          logDate: DateTime(2026, 12, 22),
          todayTimes: late,
          now: at(15),
        ),
        late['magrib'],
      );
    }
  });

  test('past dates and a missing schedule are never blocked', () {
    expect(opens('isya', at(6), logDate: DateTime(2026, 12, 21)), isNull);
    expect(
      prayerOpensAt(
        prayerKey: 'isya',
        logDate: DateTime(2026, 12, 22),
        todayTimes: const {},
        now: at(6),
      ),
      isNull,
    );
  });
}
