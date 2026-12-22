import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/core/widgets/status_bar_icons.dart';

/// The colour of the phone's clock and battery icons, as last sent to it.
Brightness? get _icons => SystemChrome.latestStyle?.statusBarIconBrightness;

Widget _app(ThemeMode mode, Widget home) => MaterialApp(
  theme: AppTheme.lightTheme,
  darkTheme: AppTheme.darkTheme,
  themeMode: mode,
  builder: (context, child) => StatusBarIcons(child: child!),
  home: home,
);

void main() {
  const wanted = {
    ThemeMode.light: Brightness.dark,
    ThemeMode.dark: Brightness.light,
  };

  for (final MapEntry(key: mode, value: icons) in wanted.entries) {
    testWidgets('${mode.name}: readable icons above an app bar', (
      tester,
    ) async {
      // The page where a surah is read has an app bar with no colour of its
      // own; its icons were white on the light page.
      await tester.pumpWidget(
        _app(mode, Scaffold(appBar: AppBar(title: const Text('Al-Baqarah')))),
      );
      await tester.pumpAndSettle();
      expect(_icons, icons);
    });

    testWidgets('${mode.name}: readable icons on a page without an app bar', (
      tester,
    ) async {
      // What another page or the system left behind.
      SystemChrome.setSystemUIOverlayStyle(
        SystemUiOverlayStyle(
          statusBarIconBrightness: icons == Brightness.dark
              ? Brightness.light
              : Brightness.dark,
        ),
      );
      await tester.pumpWidget(_app(mode, const Scaffold(body: Text('Home'))));
      await tester.pumpAndSettle();
      expect(_icons, icons);
    });
  }

  testWidgets('the icons follow when the theme is changed', (tester) async {
    const page = Scaffold(body: Text('Settings'));
    await tester.pumpWidget(_app(ThemeMode.light, page));
    await tester.pumpAndSettle();
    expect(_icons, Brightness.dark);

    await tester.pumpWidget(_app(ThemeMode.dark, page));
    await tester.pumpAndSettle();
    expect(_icons, Brightness.light);
  });

  testWidgets('the status bar has no colour of its own', (tester) async {
    await tester.pumpWidget(_app(ThemeMode.light, const Scaffold()));
    await tester.pumpAndSettle();
    expect(SystemChrome.latestStyle?.statusBarColor, Colors.transparent);
    // iOS names what is behind the icons instead.
    expect(SystemChrome.latestStyle?.statusBarBrightness, Brightness.light);
  });
}
