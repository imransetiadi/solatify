import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/utils/timezone_database.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_timezone_service.dart';
import 'package:timezone/timezone.dart' as tz;

void main() {
  const countries = <String, String>{
    'Senegal': 'Africa/Dakar',
    'Mali': 'Africa/Bamako',
    'Niger': 'Africa/Niamey',
    'Chad': 'Africa/Ndjamena',
    'Somalia': 'Africa/Mogadishu',
    'Ethiopia': 'Africa/Addis_Ababa',
    'Kenya': 'Africa/Nairobi',
    'Tanzania': 'Africa/Dar_es_Salaam',
    'Ghana': 'Africa/Accra',
    "Côte d'Ivoire": 'Africa/Abidjan',
    'Tajikistan': 'Asia/Dushanbe',
    'Kyrgyzstan': 'Asia/Bishkek',
    'Azerbaijan': 'Asia/Baku',
    'Albania': 'Europe/Tirane',
    'Kosovo': 'Europe/Belgrade',
    'North Macedonia': 'Europe/Skopje',
    'Poland': 'Europe/Warsaw',
    'Portugal': 'Europe/Lisbon',
    'Greece': 'Europe/Athens',
    'Bulgaria': 'Europe/Sofia',
    'Finland': 'Europe/Helsinki',
    'Myanmar': 'Asia/Yangon',
    'Cambodia': 'Asia/Phnom_Penh',
    'Nepal': 'Asia/Kathmandu',
    // Indonesian names from the device geocoder.
    'Polandia': 'Europe/Warsaw',
    'Yunani': 'Europe/Athens',
    'Kamboja': 'Asia/Phnom_Penh',
    'Afganistan': 'Asia/Kabul',
    'Yaman': 'Asia/Aden',
    'Irlandia': 'Europe/Dublin',
    'Pantai Gading': 'Africa/Abidjan',
    'Jibuti': 'Africa/Djibouti',
    'Komoro': 'Indian/Comoro',
    'Kamerun': 'Africa/Douala',
    'Mozambik': 'Africa/Maputo',
    'Makedonia Utara': 'Europe/Skopje',
  };

  test('listed countries resolve to a real timezone', () {
    TimezoneDatabase.ensureInitialized();
    for (final entry in countries.entries) {
      final zone = PrayerTimezoneService.inferTimezoneName(
        latitude: 0,
        longitude: 0,
        country: 'Somewhere, ${entry.key}',
      );
      expect(zone, entry.value, reason: entry.key);
      expect(() => tz.getLocation(zone), returnsNormally, reason: entry.key);
    }
  });

  test('names that merely contain a listed word do not match', () {
    // Somalia contains "mali", Nigeria contains "niger", Romania "oman".
    String zone(String country) => PrayerTimezoneService.inferTimezoneName(
      latitude: 9,
      longitude: 8,
      country: country,
    );
    expect(zone('Lagos, Nigeria'), 'Africa/Lagos');
    expect(zone('Mogadishu, Somalia'), 'Africa/Mogadishu');
    expect(zone('Bucharest, Romania'), isNot('Asia/Muscat'));
  });

  test('DST countries now get DST instead of a fixed offset', () {
    TimezoneDatabase.ensureInitialized();
    final zone = PrayerTimezoneService.inferTimezoneName(
      latitude: 52.2,
      longitude: 21.0,
      country: 'Warsaw, Poland',
    );
    final summer = tz.TZDateTime(tz.getLocation(zone), 2026, 7, 1, 12);
    final winter = tz.TZDateTime(tz.getLocation(zone), 2026, 1, 1, 12);
    expect(summer.timeZoneOffset.inHours, 2);
    expect(winter.timeZoneOffset.inHours, 1);
  });
}
