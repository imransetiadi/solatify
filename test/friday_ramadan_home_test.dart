import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/ramadan_card.dart';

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
    expect(RamadanCard.shows(DateTime(2027, 2, 7)), isFalse);
    expect(RamadanCard.shows(DateTime(2027, 2, 8)), isTrue);
    expect(
      RamadanCard.shows(DateTime(2027, 2, 7), hijriDayAdjustment: 1),
      isTrue,
    );
    expect(RamadanCard.shows(DateTime(2027, 4, 20)), isFalse);
  });

  testWidgets('the Ramadan card shows suhoor and iftar times', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RamadanCard(
            subuh: DateTime(2027, 2, 20, 4, 38),
            magrib: DateTime(2027, 2, 20, 18, 17),
          ),
        ),
      ),
    );
    expect(find.text('Sahur berakhir saat Subuh: 04:38'), findsOneWidget);
    expect(find.text('Berbuka saat Magrib: 18:17'), findsOneWidget);
  });
}
