import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  // Not checked: the Qur'an translation in assets, which must stay exactly
  // as published, and the search code, which lists the other spellings.
  const otherSpellings = {
    'salat': 'shalat|sholat|solat',
    'Ramadan': 'ramadhan|romadhon|romadon',
    'Al-Qur\'an': 'al-quran|al quran',
    'surah pendek': 'surat pendek',
    'Minggu': '\'ahad\'',
    'kamu': 'anda',
  };
  const kinds = ['.dart', '.kt', '.xml', '.plist', '.strings'];

  for (final MapEntry(key: spelling, value: others) in otherSpellings.entries) {
    test('the app writes "$spelling" one way', () {
      final pattern = RegExp('(?<!\\w)($others)(?!\\w)', caseSensitive: false);
      final found = [
        for (final file in [
          for (final folder in ['lib', 'android/app/src/main', 'ios/Runner'])
            ...Directory(folder).listSync(recursive: true),
        ])
          if (file is File &&
              kinds.any(file.path.endsWith) &&
              !file.path.endsWith('search_text.dart'))
            for (final (index, line) in file.readAsLinesSync().indexed)
              if (!line.trimLeft().startsWith('//') && pattern.hasMatch(line))
                '${file.path}:${index + 1}: ${line.trim()}',
      ];
      expect(found, isEmpty);
    });
  }
}
