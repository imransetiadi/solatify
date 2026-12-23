import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/features/quran/data/bundled_quran.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';
import 'package:solatify/features/quran/domain/surah_search.dart';
import 'package:solatify/features/quran/domain/verse_place.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<Surah> surahs;
  setUpAll(() async => surahs = await BundledQuran().surahList());

  List<(int, int)>? places(String text) {
    final place = versePlaceIn(surahs, text);
    return place == null
        ? null
        : [for (final surah in place.surahs) (surah.number, place.verse)];
  }

  const typed = {
    '2:255': (2, 255),
    '2.255': (2, 255),
    '2 255': (2, 255),
    ' 2 : 255 ': (2, 255),
    '2/255': (2, 255),
    'QS 2:255': (2, 255),
    'QS. 2: 255': (2, 255),
    'qs2:255': (2, 255),
    '(QS 2:255)': (2, 255),
    'surah 2 ayat 255': (2, 255),
    '2 ayat 255': (2, 255),
    '2:255-257': (2, 255),
    '٢:٢٥٥': (2, 255),
    '۲:۲۵۵': (2, 255),
    'baqarah 255': (2, 255),
    'al baqarah 255': (2, 255),
    'Al-Baqarah: 255': (2, 255),
    'QS. Al-Baqarah: 255': (2, 255),
    'Q.S. Al-Baqarah: 255': (2, 255),
    'QS. Al-Baqarah [2]: 255': (2, 255),
    'Al-Baqarah/2: 255': (2, 255),
    '(QS. Al-Baqarah 2: 255–257)': (2, 255),
    'al-baqarah ayat 255': (2, 255),
    'ayat 255 al baqarah': (2, 255),
    'ayat 255 surat al-baqarah': (2, 255),
    'verse 255 of al-baqarah': (2, 255),
    'yasin 9': (36, 9),
    'yasin9': (36, 9),
    'ya sin ayat 9': (36, 9),
    'surah yaseen verse 9': (36, 9),
    'al kahfi 1-10': (18, 1),
    'ali imran 190': (3, 190),
    'ali imran 190-191': (3, 190),
    'qaf 16': (50, 16),
    'thaha 14': (20, 14),
    'an nas 1': (114, 1),
    'ar rahman 13': (55, 13),
  };
  for (final MapEntry(key: text, value: place) in typed.entries) {
    test('"$text"', () => expect(places(text), [place]));
  }

  test('a part of a name finds every surah with that verse', () {
    // Al-Baqarah (286 verses) and Al-Qari'ah (11).
    expect(places('qar 5'), containsAll([(2, 5), (101, 5)]));
    expect(places('qar 200'), [(2, 200)]);
  });

  test('a surah without that verse is still the one that was asked for', () {
    expect(places('2:300'), [(2, 300)]);
    expect(places('al kautsar 4'), [(108, 4)]);
    expect(places('2:0'), [(2, 0)]);
    expect(surahs[1].hasVerse(286), isTrue);
    expect(surahs[1].hasVerse(287), isFalse);
    expect(surahs[1].hasVerse(0), isFalse);
  });

  test('other searches are not places', () {
    for (final text in [
      '',
      '2',
      '114',
      '2:',
      'surah 2',
      'al baqarah',
      '115:1',
      '0:5',
      'ayat 9',
      'ayat kursi',
      'puasa 30',
      'al 5',
      '40 malam',
      'juz 30',
      '2:255:1',
      '2:2555',
      'الله',
    ]) {
      expect(places(text), isNull, reason: text);
    }
  });

  test('a number after the word surah is that surah', () {
    expect(searchSurahs(surahs, 'surah 36').single.number, 36);
    expect(searchSurahs(surahs, 'QS. 36').single.number, 36);
  });
}
