import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/features/notifications/data/services/notification_service.dart';
import 'package:solatify/features/notifications/domain/services/prayer_notification_planner.dart';

/// Every notification text the app can send, in both languages. A change
/// to any wording must update this table on purpose, which keeps prayer
/// names, times and the reminder/started distinction from drifting.
void main() {
  const location = 'Bekasi';
  const time = '12:00';

  // (prayer, english, friday, reminder minutes) -> [title, body]
  final cases = <(String, bool, bool, int?), List<String>>{
    ('subuh', false, false, null): [
      'Waktu Subuh - Bekasi',
      'Telah masuk waktu salat Subuh di wilayah Bekasi pada pukul 12:00. Mulailah persiapan untuk menunaikan ibadah Subuh.',
    ],
    ('dzuhur', false, false, null): [
      'Waktu Dzuhur - Bekasi',
      'Telah masuk waktu salat Dzuhur di wilayah Bekasi pada pukul 12:00. Segera tunaikan salat Dzuhur.',
    ],
    ('ashar', false, false, null): [
      'Waktu Ashar - Bekasi',
      'Telah masuk waktu salat Ashar di wilayah Bekasi pada pukul 12:00. Jangan lewatkan waktu salat Ashar.',
    ],
    ('magrib', false, false, null): [
      'Waktu Magrib - Bekasi',
      'Telah masuk waktu salat Magrib di wilayah Bekasi pada pukul 12:00. Bukalah puasa (jika sedang berpuasa) dan segera salat Magrib.',
    ],
    ('isya', false, false, null): [
      'Waktu Isya - Bekasi',
      'Telah masuk waktu salat Isya di wilayah Bekasi pada pukul 12:00. Sempurnakan ibadah Isya Anda sebelum tidur.',
    ],
    for (final (key, name) in const [
      ('subuh', 'Subuh'),
      ('dzuhur', 'Dzuhur'),
      ('ashar', 'Ashar'),
      ('magrib', 'Magrib'),
      ('isya', 'Isya'),
    ])
      (key, false, false, 10): [
        '$name 10 menit lagi - Bekasi',
        'Waktu salat $name di wilayah Bekasi masuk pukul 12:00. Bersiaplah untuk salat.',
      ],
    ('dzuhur', false, true, null): [
      'Waktu Dzuhur (Jumat) - Bekasi',
      'Telah masuk waktu Dzuhur di wilayah Bekasi pada pukul 12:00. Hari ini Jumat: waktu salat Jumat bagi yang menunaikannya.',
    ],
    ('dzuhur', false, true, 10): [
      'Dzuhur (Jumat) 10 menit lagi - Bekasi',
      'Waktu salat Dzuhur (Jumat) di wilayah Bekasi masuk pukul 12:00. Bersiaplah untuk salat.',
    ],
    ('sahur', false, false, 45): [
      'Sahur: Subuh 45 menit lagi - Bekasi',
      'Sahur di wilayah Bekasi berakhir saat Subuh: 12:00.',
    ],
    ('sahur', true, false, 45): [
      'Suhoor: Fajr in 45 min - Bekasi',
      'Suhoor in Bekasi ends at Fajr: 12:00.',
    ],
    ('subuh', true, false, null): [
      'Fajr time - Bekasi',
      'It is now time for Fajr in Bekasi (12:00). Get ready for the Fajr prayer.',
    ],
    ('dzuhur', true, false, null): [
      'Dhuhr time - Bekasi',
      'It is now time for Dhuhr in Bekasi (12:00). Take a moment to pray Dhuhr.',
    ],
    ('ashar', true, false, null): [
      'Asr time - Bekasi',
      "It is now time for Asr in Bekasi (12:00). Don't miss the Asr prayer.",
    ],
    ('magrib', true, false, null): [
      'Maghrib time - Bekasi',
      'It is now time for Maghrib in Bekasi (12:00). Break your fast (if fasting) and pray Maghrib.',
    ],
    ('isya', true, false, null): [
      'Isha time - Bekasi',
      'It is now time for Isha in Bekasi (12:00). Complete the Isha prayer before you sleep.',
    ],
    for (final (key, name) in const [
      ('subuh', 'Fajr'),
      ('dzuhur', 'Dhuhr'),
      ('ashar', 'Asr'),
      ('magrib', 'Maghrib'),
      ('isya', 'Isha'),
    ])
      (key, true, false, 10): [
        '$name in 10 min - Bekasi',
        '$name in Bekasi begins at 12:00. Get ready to pray.',
      ],
    ('dzuhur', true, true, null): [
      "Dhuhr (Jumu'ah) time - Bekasi",
      "It is now Dhuhr time in Bekasi (12:00). Today is Friday: time for Jumu'ah for those who attend it.",
    ],
    ('dzuhur', true, true, 10): [
      "Dhuhr (Jumu'ah) in 10 min - Bekasi",
      "Dhuhr (Jumu'ah) in Bekasi begins at 12:00. Get ready to pray.",
    ],
  };

  for (final entry in cases.entries) {
    final (prayer, english, friday, reminder) = entry.key;
    test('$prayer ${english ? 'en' : 'id'}'
        '${friday ? ' friday' : ''}${reminder != null ? ' reminder' : ''}', () {
      expect(
        NotificationService.getNotificationTitle(
          prayer,
          location,
          isEnglish: english,
          reminderMinutes: reminder,
          isFriday: friday,
        ),
        entry.value[0],
      );
      expect(
        NotificationService.getNotificationMessage(
          prayer,
          location,
          time,
          isEnglish: english,
          reminderMinutes: reminder,
          isFriday: friday,
        ),
        entry.value[1],
      );
    });
  }

  test('a reminder never says the prayer time has started', () {
    for (final entry in cases.entries.where((e) => e.key.$4 != null)) {
      expect(entry.value[1], isNot(contains('Telah masuk')));
      expect(entry.value[1], isNot(contains('It is now')));
    }
  });

  test('the title names only the town, because it gets one line', () {
    const semarang = 'Semarang, Jawa Tengah, Indonesia';
    String title(String key, String place, {int? minutes}) =>
        NotificationService.getNotificationTitle(
          key,
          place,
          reminderMinutes: minutes,
        );

    expect(title('dzuhur', semarang), 'Waktu Dzuhur - Semarang');
    expect(
      title('dzuhur', semarang, minutes: 10),
      'Dzuhur 10 menit lagi - Semarang',
    );
    expect(
      title(suhoorNotificationKey, semarang, minutes: 45),
      'Sahur: Subuh 45 menit lagi - Semarang',
    );
    // The text below it keeps the whole name.
    expect(
      NotificationService.getNotificationMessage('dzuhur', semarang, time),
      contains(semarang),
    );
    // Half of the coordinates would say nothing.
    expect(
      title('dzuhur', 'GPS -6.99, 110.42'),
      'Waktu Dzuhur - GPS -6.99, 110.42',
    );
  });

  test('on Friday only Dhuhr changes', () {
    for (final prayer in ['subuh', 'ashar', 'magrib', 'isya']) {
      for (final english in [false, true]) {
        expect(
          NotificationService.getNotificationTitle(
            prayer,
            location,
            isEnglish: english,
            isFriday: true,
          ),
          NotificationService.getNotificationTitle(
            prayer,
            location,
            isEnglish: english,
          ),
        );
        expect(
          NotificationService.getNotificationMessage(
            prayer,
            location,
            time,
            isEnglish: english,
            isFriday: true,
          ),
          NotificationService.getNotificationMessage(
            prayer,
            location,
            time,
            isEnglish: english,
          ),
        );
      }
    }
  });
}
