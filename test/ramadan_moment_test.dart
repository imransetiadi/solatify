import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/features/hijri_calendar/data/datasources/hijri_calendar_local_data_source.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_correction.dart';
import 'package:solatify/features/hijri_calendar/presentation/hijri_date_label.dart';
import 'package:solatify/features/prayer_schedule/domain/services/ramadan_moment.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/ramadan_card.dart';

Map<String, DateTime> _times(int month, int day) => {
  'subuh': DateTime(2027, month, day, 4, 38),
  'dzuhur': DateTime(2027, month, day, 12, 6),
  'magrib': DateTime(2027, month, day, 18, 17),
};

/// Umm al-Qura: 1 Ramadan 1448 is 8 February 2027, 1 Shawwal is 9 March.
RamadanMoment? _at(DateTime now, {int adjustment = 0}) {
  final next = DateTime(now.year, now.month, now.day + 1);
  return ramadanMomentAt(
    now,
    today: _times(now.month, now.day),
    tomorrow: _times(next.month, next.day),
    hijri: HijriCorrection(days: adjustment),
  );
}

void main() {
  test('by day it waits for iftar', () {
    final moment = _at(DateTime(2027, 2, 20, 15, 5))!;
    expect(moment.day, 13);
    expect(moment.goal, RamadanGoal.iftar);
    expect(moment.remaining, const Duration(hours: 3, minutes: 12));
    expect(moment.isTomorrow, isFalse);
  });

  test('before Fajr it waits for the end of suhoor of the same day', () {
    final moment = _at(DateTime(2027, 2, 20, 3, 53))!;
    expect(moment.day, 13);
    expect(moment.goal, RamadanGoal.suhoorEnds);
    expect(moment.remaining, const Duration(minutes: 45));
  });

  test('from Maghrib on it shows the next day', () {
    final moment = _at(DateTime(2027, 2, 20, 18, 17))!;
    expect(moment.day, 14);
    expect(moment.goal, RamadanGoal.suhoorEnds);
    expect(moment.fajr, DateTime(2027, 2, 21, 4, 38));
    expect(moment.isTomorrow, isTrue);
  });

  test('the first suhoor is shown the evening before day 1', () {
    expect(_at(DateTime(2027, 2, 7, 18, 16)), isNull);
    final moment = _at(DateTime(2027, 2, 7, 18, 30))!;
    expect(moment.day, 1);
    expect(moment.goal, RamadanGoal.suhoorEnds);
    expect(moment.isTomorrow, isTrue);
  });

  test('nothing is left after Maghrib of the last day', () {
    expect(_at(DateTime(2027, 3, 8, 18, 16))!.goal, RamadanGoal.iftar);
    expect(_at(DateTime(2027, 3, 8, 18, 17)), isNull);
    expect(_at(DateTime(2027, 3, 9, 3)), isNull);
  });

  test('it follows the Hijri day adjustment', () {
    // Starting a day later than Umm al-Qura.
    expect(_at(DateTime(2027, 2, 8, 12), adjustment: 1), isNull);
    expect(_at(DateTime(2027, 2, 9, 12), adjustment: 1)!.day, 1);
    expect(_at(DateTime(2027, 2, 7, 12), adjustment: -1)!.day, 1);
  });

  test('Ramadan starts on the day the Hijri calendar and the widget '
      'show', () {
    for (var adjustment = -2; adjustment <= 2; adjustment++) {
      final start = buildHijriEvents(
        DateTime(2027, 1, 15),
        hijri: HijriCorrection(days: adjustment),
      ).firstWhere((event) => event.hijriMonth == 9 && event.hijriDay == 1);
      final date = start.gregorianDate;
      expect(date, DateTime(2027, 2, 8 + adjustment));
      expect(ramadanDay(date, hijri: HijriCorrection(days: adjustment)), 1);
      expect(
        ramadanDay(
          DateTime(date.year, date.month, date.day - 1),
          hijri: HijriCorrection(days: adjustment),
        ),
        isNull,
      );
      expect(
        hijriLabelOfDay(
          date,
          hijri: HijriCorrection(days: adjustment),
          isEnglish: false,
        ),
        '1 Ramadan 1448 H',
      );
    }
  });

  test('missing times show nothing', () {
    expect(
      ramadanMomentAt(DateTime(2027, 2, 20), today: {}, tomorrow: {}),
      isNull,
    );
  });

  Future<void> pumpCard(WidgetTester tester, DateTime now, String language) =>
      tester
          .pumpWidget(
            MaterialApp(
              locale: Locale(language),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: Scaffold(body: RamadanCard.live(_at(now)!)),
            ),
          )
          .then((_) => tester.pumpAndSettle());

  testWidgets('the card counts down in Indonesian', (tester) async {
    await pumpCard(tester, DateTime(2027, 2, 20, 15, 5), 'id');
    expect(find.text('Ramadan hari ke-13'), findsOneWidget);
    expect(find.text('Berbuka 3 jam 12 menit lagi'), findsOneWidget);

    await pumpCard(tester, DateTime(2027, 2, 20, 18, 16, 30), 'id');
    expect(find.text('Berbuka kurang dari 1 menit lagi'), findsOneWidget);

    await pumpCard(tester, DateTime(2027, 2, 20, 22, 38), 'id');
    expect(find.text('Besok Ramadan hari ke-14'), findsOneWidget);
    expect(find.text('Sahur berakhir 6 jam lagi'), findsOneWidget);
    expect(find.textContaining('penetapan resmi'), findsNothing);
  });

  testWidgets('day 1 says that the official date may differ', (tester) async {
    await pumpCard(tester, DateTime(2027, 2, 7, 23), 'en');
    expect(find.text('Tomorrow is Ramadan day 1'), findsOneWidget);
    expect(find.text('Suhoor ends in 5 h 38 min'), findsOneWidget);
    expect(find.textContaining('may differ by a day'), findsOneWidget);
  });
}
