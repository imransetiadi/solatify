import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the app writes "salat" one way', () {
    // Not checked: the Qur'an translation in assets, which must stay exactly
    // as published, and the search code, which lists the other spellings.
    final otherSpelling = RegExp(
      r'\b(shalat|sholat|solat)\b',
      caseSensitive: false,
    );
    final found = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            !file.path.endsWith('search_text.dart'))
          for (final (index, line) in file.readAsLinesSync().indexed)
            if (!line.trimLeft().startsWith('//') &&
                otherSpelling.hasMatch(line))
              '${file.path}:${index + 1}: ${line.trim()}',
    ];
    expect(found, isEmpty);
  });
}
