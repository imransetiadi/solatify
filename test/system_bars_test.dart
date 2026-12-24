import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/core/widgets/system_bars.dart';

/// The colour of the phone's clock and battery icons, as last sent to it.
Brightness? get _icons => SystemChrome.latestStyle?.statusBarIconBrightness;

Widget _app(ThemeMode mode, Widget home) => MaterialApp(
  theme: AppTheme.lightTheme,
  darkTheme: AppTheme.darkTheme,
  themeMode: mode,
  builder: (context, child) => SystemBars(child: child!),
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

  for (final MapEntry(key: mode, value: icons) in wanted.entries) {
    for (final hasAppBar in [true, false]) {
      testWidgets(
        '${mode.name}, app bar $hasAppBar: the navigation buttons suit the app',
        (tester) async {
          // The phone has the other theme than the app. Android then drew a
          // pale strip behind the buttons of a dark page.
          tester.platformDispatcher.platformBrightnessTestValue = icons;
          addTearDown(
            tester.platformDispatcher.clearPlatformBrightnessTestValue,
          );
          await tester.pumpWidget(
            _app(mode, Scaffold(appBar: hasAppBar ? AppBar() : null)),
          );
          await tester.pumpAndSettle();
          final style = SystemChrome.latestStyle!;
          expect(style.systemNavigationBarIconBrightness, icons);
          expect(style.systemNavigationBarContrastEnforced, isFalse);
          expect(
            style.systemNavigationBarColor,
            icons == Brightness.light ? AppTheme.darkCard : AppTheme.lightCard,
          );
          expect(style.statusBarIconBrightness, icons);
        },
      );
    }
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

  testWidgets('opened again after Back, the new window gets the colours', (
    tester,
  ) async {
    Future<void> phoneSays(AppLifecycleState state) =>
        tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          'flutter/lifecycle',
          const StringCodec().encodeMessage('$state'),
          (_) {},
        );
    addTearDown(() => phoneSays(AppLifecycleState.resumed));
    await tester.pumpWidget(_app(ThemeMode.light, const Scaffold()));
    await tester.pumpAndSettle();

    await phoneSays(AppLifecycleState.detached);
    // A frame that was already under way when the app was closed.
    tester.binding.scheduleForcedFrame();
    await tester.pump();

    final sent = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemChrome.setSystemUIOverlayStyle') {
          sent.add((call.arguments as Map)['statusBarIconBrightness']);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await phoneSays(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(sent, ['Brightness.dark']);
  });

  testWidgets('the status bar has no colour of its own', (tester) async {
    await tester.pumpWidget(_app(ThemeMode.light, const Scaffold()));
    await tester.pumpAndSettle();
    expect(SystemChrome.latestStyle?.statusBarColor, Colors.transparent);
    // iOS names what is behind the icons instead.
    expect(SystemChrome.latestStyle?.statusBarBrightness, Brightness.light);
  });

  test('Android 15+ leaves the colour of the buttons to the app', () {
    // As long as the activity names no colour, Android goes by the theme of
    // the phone and forces dark buttons on a dark page.
    final activity = File(
      'android/app/src/main/kotlin/com/solatify/app/solatify/MainActivity.kt',
    ).readAsStringSync();
    expect(
      activity,
      matches(
        RegExp(
          r'VANILLA_ICE_CREAM\) \{[^}]*'
          r'window\.navigationBarColor = Color\.TRANSPARENT',
        ),
      ),
    );
  });
}
