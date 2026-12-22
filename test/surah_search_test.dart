import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';
import 'package:solatify/features/quran/domain/surah_search.dart';

/// Ways people type the names, by surah number.
const _typed = <int, List<String>>{
  1: ['fatihah', 'alfatihah', 'al fatiha', 'fatiha'],
  2: ['baqarah', 'al baqoroh', 'albaqarah'],
  3: ['ali imron', 'al imran'],
  4: ['annisa', 'an nisaa'],
  5: ['maidah', 'almaidah'],
  6: ['al anam'],
  7: ['al araf'],
  9: ['taubah', 'at tawbah'],
  10: ['yunus'],
  12: ['yusuf', 'yusup'],
  13: ['rad'],
  16: ['nahl'],
  17: ['isra'],
  18: [
    'al kahfi',
    'kahfi',
    'alkahfi',
    'al kahf',
    'surat al kahfi',
    'surah kahfi',
  ],
  19: ['maryam', 'mariam'],
  20: ['thaha', 'taha', 'ta ha', 'thoha'],
  22: ['hajj'],
  23: ['al mukminun', 'al muminun'],
  24: ['nur'],
  25: ['furqon'],
  26: ['asy syuara'],
  28: ['qashash', 'qasas'],
  29: ['ankabut'],
  30: ['rum'],
  31: ['lukman', 'luqman'],
  32: ['sajdah', 'as sajadah'],
  33: ['ahzab'],
  36: ['yasin', 'ya sin', 'yaasiin', 'yaseen'],
  37: ['shaffat', 'as saffat'],
  38: ['shad', 'shod'],
  39: ['zumar'],
  40: ['ghafir'],
  41: ['fushshilat', 'fushilat'],
  42: ['asy syura', 'ash shura'],
  44: ['dukhan'],
  45: ['jatsiyah', 'al jathiya'],
  46: ['ahqaf'],
  48: ['al fath', 'fath'],
  49: ['hujurat'],
  50: ['qof', 'qaf'],
  51: ['dzariyat', 'adz dzariyat'],
  52: ['thur'],
  53: ['najm'],
  55: ['ar rahman', 'arrahman', 'ar rohman', 'rahman'],
  56: ['waqiah', 'al waqiah', 'alwaqiah', "waqi'ah"],
  59: ['hasyr', 'al hashr'],
  61: ['shaff'],
  62: ['jumuah', 'al jumat', 'jumah'],
  65: ['thalaq', 'talaq'],
  67: ['almulk', 'al mulk', 'tabarak'],
  69: ['haqqah'],
  70: ['maarij'],
  72: ['jin'],
  73: ['muzammil', 'muzzammil'],
  74: ['mudatsir', 'al muddatsir', 'muddaththir'],
  75: ['qiyamah'],
  76: ['insan'],
  78: ['naba', 'an naba'],
  79: ['naziat'],
  80: ['abasa'],
  83: ['muthaffifin'],
  86: ['tariq', 'thariq'],
  87: ['ala'],
  88: ['ghasyiyah', 'al ghashiyah'],
  89: ['fajr'],
  91: ['syams', 'ash shams'],
  92: ['lail', 'layl'],
  93: ['dhuha', 'ad dhuha', 'adh dhuha'],
  94: ['insyirah', 'al insyirah', 'alam nasyrah', 'syarh'],
  95: ['tin'],
  96: ['alaq', 'iqra'],
  97: ['qadar', 'al qadr', 'lailatul qadar'],
  98: ['bayyinah'],
  99: ['zalzalah'],
  100: ['adiyat'],
  101: ['qariah'],
  102: ['takatsur', 'at takathur'],
  103: ['ashr', 'al ashr', 'wal ashri', 'asr'],
  104: ['humazah'],
  105: ['fil'],
  106: ['quraisy', 'quraish'],
  107: ['maun'],
  108: ['kautsar', 'al kautsar', 'kawthar'],
  109: ['kafirun', 'kafiruun'],
  110: ['nashr'],
  111: ['lahab', 'masad'],
  112: ['ikhlas', 'al ikhlash'],
  113: ['falaq'],
  114: ['annas', 'an nas', 'an naas'],
};

void main() {
  final surahs = [
    for (final json
        in jsonDecode(File('assets/quran/surah_index.json').readAsStringSync())
            as List<dynamic>)
      Surah.fromJson(Map<String, dynamic>.from(json as Map)),
  ];
  List<int> find(String text) => [
    for (final surah in searchSurahs(surahs, text)) surah.number,
  ];

  for (final MapEntry(key: number, value: spellings) in _typed.entries) {
    test('surah $number: ${spellings.join(', ')}', () {
      for (final spelling in spellings) {
        final found = find(spelling);
        // Near enough to the top to be seen without scrolling.
        expect(found.take(5), contains(number), reason: '$spelling $found');
      }
    });
  }

  test('every surah is found by the name the app shows', () {
    for (final surah in surahs) {
      expect(find(surah.name), contains(surah.number));
      expect(find(surah.name.toUpperCase()), contains(surah.number));
      expect(find('surat ${surah.name}'), contains(surah.number));
    }
  });

  test('a whole name comes before names that contain it', () {
    expect(find('ala').first, 87);
    expect(find('nas').first, 114);
    expect(find('al alaq').first, 96);
  });

  test('a number finds that surah only', () {
    expect(find('1'), [1]);
    expect(find(' 114 '), [114]);
    expect(find('115'), isEmpty);
  });

  test('the meaning is searched in both languages', () {
    expect(find('sapi'), [2]);
    expect(find('the cow'), [2]);
  });

  test('something else finds nothing, and an empty query keeps the list', () {
    expect(find('bukhari'), isEmpty);
    expect(find('  '), hasLength(114));
    expect(find('-'), hasLength(114));
  });
}
