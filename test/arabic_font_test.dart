import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/theme/arabic_font.dart';
import 'package:solatify/core/theme/theme.dart';

const _fontPath = 'assets/fonts/AmiriQuran-Regular.ttf';

void main() {
  test('the bundled font has every Arabic character the app shows', () {
    final glyphs = _codePointsOf(File(_fontPath).readAsBytesSync());
    final sources = [
      File('assets/quran/tanzil_quran_uthmani.txt'),
      ...Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart')),
    ];
    final missing = <String>{};
    for (final source in sources) {
      for (final rune in source.readAsStringSync().runes.toSet()) {
        final arabic =
            (rune >= 0x600 && rune <= 0x6FF) ||
            (rune >= 0x750 && rune <= 0x77F) ||
            (rune >= 0x8A0 && rune <= 0x8FF) ||
            (rune >= 0xFB50 && rune <= 0xFDFF) ||
            (rune >= 0xFE70 && rune <= 0xFEFE);
        if (arabic && !glyphs.contains(rune)) {
          missing.add('U+${rune.toRadixString(16)} in ${source.path}');
        }
      }
    }
    expect(missing, isEmpty);
  });

  test('the font is small, licensed and declared', () {
    expect(File(_fontPath).lengthSync(), lessThan(160 * 1024));
    expect(
      File('assets/fonts/AmiriQuran-OFL.txt').readAsStringSync(),
      contains('SIL OPEN FONT LICENSE'),
    );
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('family: $arabicFontFamily'));
    expect(pubspec, contains(_fontPath));
  });

  test('both themes fall back to it for Arabic in ordinary text', () {
    for (final ThemeData theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      expect(
        theme.textTheme.bodyMedium!.fontFamilyFallback,
        contains(arabicFontFamily),
      );
      expect(
        theme.textTheme.titleLarge!.fontFamilyFallback,
        contains(arabicFontFamily),
      );
    }
  });

  test('the phone font comes before Amiri, which has Latin letters too', () {
    final glyphs = _codePointsOf(File(_fontPath).readAsBytesSync());
    expect(glyphs, contains('a'.codeUnitAt(0)));

    for (final ThemeData theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      for (final style in [
        theme.textTheme.bodyMedium!,
        theme.textTheme.titleLarge!,
        theme.textTheme.displaySmall!,
        theme.primaryTextTheme.titleLarge!,
      ]) {
        expect(style.fontFamilyFallback, ['sans-serif', arabicFontFamily]);
      }
    }
  });

  test(
    'Arabic is marked as Arabic, or its comma changes in Indonesian',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      await (FontLoader(
        arabicFontFamily,
      )..addFont(rootBundle.load(_fontPath))).load();
      Future<Uint8List> drawn(String text, String language) async {
        final painter = TextPainter(
          text: TextSpan(
            text: text,
            style: const TextStyle(
              fontFamily: arabicFontFamily,
              fontSize: 40,
              height: 2,
              color: Colors.black,
            ),
          ),
          locale: Locale(language),
          textDirection: TextDirection.rtl,
        )..layout();
        final recorder = ui.PictureRecorder();
        painter.paint(Canvas(recorder), Offset.zero);
        final image = await recorder.endRecording().toImage(80, 80);
        return (await image.toByteData())!.buffer.asUint8List();
      }

      // Why the mark is needed: the same comma, in two languages.
      expect(
        listEquals(await drawn('ا، ا', 'id'), await drawn('ا، ا', 'ar')),
        isFalse,
        reason: 'the font no longer differs: the marks may not be needed',
      );

      for (final file
          in Directory('lib')
              .listSync(recursive: true)
              .whereType<File>()
              .where((f) => f.path.endsWith('.dart'))) {
        final source = file.readAsStringSync();
        expect(
          RegExp(r"locale: (const )?Locale\('ar'\)").allMatches(source).length,
          greaterThanOrEqualTo(
            'fontFamily: arabicFontFamily'.allMatches(source).length,
          ),
          reason:
              '${file.path}: a text in the Arabic font without its language',
        );
      }
    },
  );
}

/// Code points in the font's Unicode format 4 `cmap` table.
Set<int> _codePointsOf(Uint8List bytes) {
  final data = ByteData.sublistView(bytes);
  var cmap = 0;
  for (var i = 0; i < data.getUint16(4); i++) {
    final record = 12 + i * 16;
    if (String.fromCharCodes(bytes, record, record + 4) == 'cmap') {
      cmap = data.getUint32(record + 8);
    }
  }
  final points = <int>{};
  for (var t = 0; t < data.getUint16(cmap + 2); t++) {
    final table = cmap + data.getUint32(cmap + 4 + t * 8 + 4);
    if (data.getUint16(table) != 4) continue;
    final segX2 = data.getUint16(table + 6);
    for (var s = 0; s < segX2; s += 2) {
      final end = data.getUint16(table + 14 + s);
      final start = data.getUint16(table + 16 + segX2 + s);
      final delta = data.getUint16(table + 16 + segX2 * 2 + s);
      final rangeAt = table + 16 + segX2 * 3 + s;
      final range = data.getUint16(rangeAt);
      for (var c = start; c <= end && c != 0xFFFF; c++) {
        final glyph = range == 0
            ? (c + delta) & 0xFFFF
            : data.getUint16(rangeAt + range + (c - start) * 2);
        if (glyph != 0) points.add(c);
      }
    }
  }
  return points;
}
