import 'package:adhan/adhan.dart' show HighLatitudeRule;
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

/// Where the twilight lasts all night, the middle-of-the-night rule puts Isha
/// and the next Fajr at the same moment. Rounding must not put Isha after it.
void main() {
  tzdata.initializeTimeZones();

  Map<String, DateTime> times(
    (double, double, String) place,
    int month,
    int day, {
    String method = 'MWL',
    HighLatitudeRule rule = HighLatitudeRule.middle_of_the_night,
    Map<String, int> offsets = const {},
  }) => PrayerCalculationService.calculatePrayerTimes(
    latitude: place.$1,
    longitude: place.$2,
    date: PrayerCalculationService.noonOn(place.$3, DateTime(2026, month, day)),
    method: method,
    timezoneName: place.$3,
    highLatitudeRule: rule,
    offsets: offsets,
  );
  String clock(DateTime? time) => time.toString().substring(11, 16);

  const london = (51.5074, -0.1278, 'Europe/London');

  for (final (city, place, nights) in const [
    ('Paris', (48.8566, 2.3522, 'Europe/Paris'), 16),
    ('London', london, 41),
    ('Moscow', (55.7558, 37.6173, 'Europe/Moscow'), 54),
    ('Helsinki', (60.1695, 24.9354, 'Europe/Helsinki'), 68),
  ]) {
    test('$city, every night of 2026', () {
      var together = 0;
      for (var day = 1; day <= 365; day++) {
        final isha = times(place, 1, day, method: 'Kemenag')['isya']!;
        final fajr = times(place, 1, day + 1, method: 'Kemenag')['subuh']!;
        expect(isha.isAfter(fajr), isFalse, reason: '$isha and $fajr');
        if (isha == fajr) together++;
      }
      expect(together, nights);
    });
  }

  test('only Isha moves, and only on those nights', () {
    // It was 01:06.
    expect(clock(times(london, 7, 8)['isya']), '01:05');
    expect(clock(times(london, 7, 9)['subuh']), '01:05');
    // With another rule there is a night between the two.
    const seventh = HighLatitudeRule.seventh_of_the_night;
    expect(clock(times(london, 7, 8, rule: seventh)['isya']), '22:23');
    // Isha at a fixed time after Maghrib stays there.
    const fairbanks = (64.8378, -147.7164, 'America/Anchorage');
    final june = times(fairbanks, 6, 21, method: 'Makkah');
    expect(june['isya']!.difference(june['magrib']!).inMinutes, 90);
  });

  test("the user's own correction of Isha is kept", () {
    final later = times(london, 7, 8, offsets: {'isya': 4});
    expect(clock(later['isya']), '01:09');
    final earlierFajr = times(london, 7, 8, offsets: {'subuh': -4});
    expect(clock(earlierFajr['isya']), '01:05');
  });
}
