import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/calculation_method_options.dart';
import 'package:solatify/features/prayer_schedule/domain/services/method_suggestion.dart';

void main() {
  test('well-established countries get a suggestion', () {
    const expected = {
      'Jawa Timur, Indonesia': 'Kemenag',
      'Singapore': 'Singapore',
      'Riyadh, Saudi Arabia': 'Makkah',
      'Dubai, United Arab Emirates': 'Dubai',
      'Doha, Qatar': 'Qatar',
      'Kuwait City, Kuwait': 'Kuwait',
      'Cairo, Egypt': 'Egypt',
      'Istanbul, Turkey': 'Turkey',
      'Tehran, Iran': 'Tehran',
      'Lahore, Pakistan': 'Karachi',
      'Dhaka, Bangladesh': 'Karachi',
      'Houston, United States': 'ISNA',
      'Toronto, Canada': 'ISNA',
      'London, United Kingdom': 'MWL',
      'Paris, France': 'MWL',
      'Berlin, Jerman': 'MWL',
      'Algiers, Algeria': 'Algeria',
      'Oran, Aljazair': 'Algeria',
      'Sfax, Tunisia': 'Tunisia',
      'Almaty, Kazakhstan': 'Kazakhstan',
      'Almaty, Kazakstan': 'Kazakhstan',
      'Bishkek, Kyrgyzstan': 'Kyrgyzstan',
      'Osh, Kirgizstan': 'Kyrgyzstan',
      'Tashkent, Uzbekistan': 'Uzbekistan',
    };
    expected.forEach((country, method) {
      expect(suggestCalculationMethod(country), method, reason: country);
    });
  });

  test('uncertain or unlisted countries get no suggestion', () {
    for (final country in [
      'Lagos, Nigeria',
      'Nairobi, Kenya',
      'Unknown',
      'Somewhere, Narnia',
      '',
    ]) {
      expect(suggestCalculationMethod(country), isNull, reason: country);
    }
  });

  test('a country is named as in an English sentence', () {
    String title(String country, String language) => AppLocalizations(
      Locale(language),
    ).methodSuggestionTitle(country, 'Muslim World League');
    expect(
      title('United Kingdom', 'en'),
      contains('in the United Kingdom use'),
    );
    expect(title('United States', 'en'), contains('in the United States use'));
    expect(title('Netherlands', 'en'), contains('in the Netherlands use'));
    expect(title('France', 'en'), contains('in France use'));
    expect(title('Belanda', 'id'), contains('di Belanda memakai'));
  });

  test('only a method after the own timetable is called official', () {
    expect(suggestsOwnTimetable('Algiers, Algeria'), isTrue);
    expect(suggestsOwnTimetable('Tashkent, Uzbekistan'), isTrue);
    expect(suggestsOwnTimetable('Paris, France'), isFalse);
    expect(suggestsOwnTimetable('Lagos, Nigeria'), isFalse);
  });

  test('the offer names what "Use it" sets besides the method', () {
    const id = AppLocalizations(Locale('id'));
    const en = AppLocalizations(Locale('en'));
    expect(
      id.ownTimetableTitle('Institute of Meteorology (Tunisia)'),
      'Metode Institute of Meteorology (Tunisia) mengikuti jadwal resmi '
      'setempat. Pakai untuk jadwalmu?',
    );
    expect(
      id.ownTimetableTitle(
        'Muftiyat (Kazakhstan)',
        hanafiAsr: true,
        shortNights: true,
      ),
      'Metode Muftiyat (Kazakhstan) mengikuti jadwal resmi setempat, dengan '
      'Ashar mazhab Hanafi dan aturan malam pendeknya. Pakai untuk jadwalmu?',
    );
    expect(
      en.ownTimetableTitle('Muslim Board (Uzbekistan)', hanafiAsr: true),
      'The Muslim Board (Uzbekistan) method follows the official local '
      'timetable, with Hanafi Asr. Use it for your times?',
    );
  });

  test('names that merely contain a listed word do not match', () {
    // "Oman" is not listed, but check word boundaries on the ones that are.
    expect(suggestCalculationMethod('Dindia, Nowhere'), isNull);
    expect(suggestCalculationMethod('Kuwaitian Hills'), isNull);
  });

  test('every suggested method exists in the picker and the engine', () {
    for (final country in [
      'Indonesia',
      'Singapore',
      'Saudi Arabia',
      'United Arab Emirates',
      'Qatar',
      'Kuwait',
      'Egypt',
      'Turkey',
      'Iran',
      'Pakistan',
      'United States',
      'United Kingdom',
      'Algeria',
      'Tunisia',
      'Kazakhstan',
      'Kyrgyzstan',
      'Uzbekistan',
    ]) {
      final method = suggestCalculationMethod(country)!;
      expect(
        calculationMethodLabels.containsKey(method),
        isTrue,
        reason: method,
      );
      expect(
        () => PrayerCalculationService.getParameters(method),
        returnsNormally,
      );
    }
  });
}
