import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_correction.dart';
import 'package:solatify/features/prayer_schedule/domain/services/ramadan_moment.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/ramadan_card.dart';
import 'package:solatify/features/prayer_widget/presentation/prayer_widget_provider.dart';

void main() {
  test('Dhuhr is named Jumuah on Fridays only, in both languages', () {
    final friday = DateTime(2027, 1, 1, 12);
    final saturday = DateTime(2027, 1, 2, 12);
    final id = AppLocalizations(const Locale('id'));
    final en = AppLocalizations(const Locale('en'));

    expect(id.prayerNameOn('dzuhur', friday), 'Dzuhur (Jumat)');
    expect(en.prayerNameOn('dzuhur', friday), "Dhuhr (Jumu'ah)");
    expect(id.prayerNameOn('dzuhur', saturday), 'Dzuhur');
    expect(id.prayerNameOn('ashar', friday), 'Ashar');
  });

  test('the Ramadan card follows the Hijri day adjustment', () {
    // 2027-02-07 is 30 Syaban 1448 (Umm al-Qura); 2027-02-08 is 1 Ramadan.
    expect(ramadanDay(DateTime(2027, 2, 7)), isNull);
    expect(ramadanDay(DateTime(2027, 2, 8)), 1);
    expect(
      ramadanDay(DateTime(2027, 2, 7), hijri: HijriCorrection(days: -1)),
      1,
    );
    expect(ramadanDay(DateTime(2027, 4, 20)), isNull);
  });

  testWidgets('the Ramadan card shows suhoor and iftar times', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RamadanCard(
            day: 13,
            subuh: DateTime(2027, 2, 20, 4, 38),
            magrib: DateTime(2027, 2, 20, 18, 17),
          ),
        ),
      ),
    );
    expect(find.text('Sahur berakhir saat Subuh: 04:38'), findsOneWidget);
    expect(find.text('Berbuka saat Magrib: 18:17'), findsOneWidget);
  });

  test('the home-screen widget names Friday Dhuhr Jumuah too', () {
    Map<String, DateTime> day(int d) => {
      'subuh': DateTime(2027, 1, d, 4, 30),
      'dzuhur': DateTime(2027, 1, d, 12, 0),
      'ashar': DateTime(2027, 1, d, 15, 20),
      'magrib': DateTime(2027, 1, d, 18, 15),
      'isya': DateTime(2027, 1, d, 19, 30),
    };
    // 1 January 2027 is a Friday.
    final names = buildPrayerWidgetSlots(
      uses24Hours: true,
      todayTimes: day(1),
      tomorrowTimes: day(2),
    ).map((slot) => slot.name).toList();
    expect(names[1], 'Dzuhur (Jumat)');
    expect(names[6], 'Dzuhur');

    final english = buildPrayerWidgetSlots(
      uses24Hours: true,
      todayTimes: day(1),
      tomorrowTimes: day(2),
      isEnglish: true,
    ).map((slot) => slot.name).toList();
    expect(english[1], "Dhuhr (Jumu'ah)");
    expect(english[0], 'Fajr');
  });
}
