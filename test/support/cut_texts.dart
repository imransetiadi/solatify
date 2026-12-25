import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The letters of the test font are wider than those of a phone. With these,
/// and [phoneTheme], a text takes as much room as on Android.
Future<void> loadPhoneFonts() async {
  // .../bin/cache/artifacts/engine/linux-x64/flutter_tester
  final artifacts = File(Platform.resolvedExecutable).parent.parent.parent;
  final roboto = FontLoader('Roboto');
  for (final weight in ['Regular', 'Medium', 'Bold', 'Black']) {
    final file = File('${artifacts.path}/material_fonts/Roboto-$weight.ttf');
    roboto.addFont(file.readAsBytes().then(ByteData.sublistView));
  }
  await roboto.load();
  final arabic = FontLoader('AmiriQuran')
    ..addFont(rootBundle.load('assets/fonts/AmiriQuran-Regular.ttf'));
  await arabic.load();
}

/// [theme] with Roboto where a style names no font: a phone takes its own
/// there, but a test takes the wide one.
ThemeData phoneTheme(ThemeData theme) {
  TextStyle? named(TextStyle? style) => style?.copyWith(fontFamily: 'Roboto');
  ButtonStyle? button(ButtonStyle? style) => style?.copyWith(
    textStyle: WidgetStatePropertyAll(named(style.textStyle?.resolve({}))),
  );
  return theme.copyWith(
    appBarTheme: theme.appBarTheme.copyWith(
      titleTextStyle: named(theme.appBarTheme.titleTextStyle),
    ),
    listTileTheme: theme.listTileTheme.copyWith(
      titleTextStyle: named(theme.listTileTheme.titleTextStyle),
      subtitleTextStyle: named(theme.listTileTheme.subtitleTextStyle),
    ),
    dialogTheme: theme.dialogTheme.copyWith(
      titleTextStyle: named(theme.dialogTheme.titleTextStyle),
      contentTextStyle: named(theme.dialogTheme.contentTextStyle),
    ),
    snackBarTheme: theme.snackBarTheme.copyWith(
      contentTextStyle: named(theme.snackBarTheme.contentTextStyle),
    ),
    chipTheme: theme.chipTheme.copyWith(
      labelStyle: named(theme.chipTheme.labelStyle),
      secondaryLabelStyle: named(theme.chipTheme.secondaryLabelStyle),
    ),
    navigationBarTheme: theme.navigationBarTheme.copyWith(
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) =>
            named(theme.navigationBarTheme.labelTextStyle?.resolve(states)),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: button(theme.elevatedButtonTheme.style),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: button(theme.filledButtonTheme.style),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: button(theme.outlinedButtonTheme.style),
    ),
    textButtonTheme: TextButtonThemeData(
      style: button(theme.textButtonTheme.style),
    ),
  );
}

/// The texts on the screen that lack room: they end in "...", or a word goes
/// on in the next line, or the last lines are cut off.
List<String> cutTexts(WidgetTester tester) => [
  for (final paragraph
      in tester.allRenderObjects.whereType<RenderParagraph>().toSet())
    // Not of the page under the present one, which is not laid out.
    if (!paragraph.debugNeedsLayout &&
        (paragraph.didExceedMaxLines ||
            paragraph.textSize.height > paragraph.size.height + 1 ||
            _breaksWord(paragraph)))
      paragraph.text.toPlainText(),
];

bool _breaksWord(RenderParagraph paragraph) {
  final text = paragraph.text.toPlainText();
  for (final word in RegExp(r"[A-Za-z0-9'’]+").allMatches(text)) {
    final boxes = paragraph.getBoxesForSelection(
      TextSelection(baseOffset: word.start, extentOffset: word.end),
    );
    if (boxes.any((box) => box.top >= boxes.first.bottom)) return true;
  }
  return false;
}
