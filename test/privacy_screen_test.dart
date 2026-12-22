import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/features/settings/presentation/screens/privacy_screen.dart';

const _screenPath =
    'lib/features/settings/presentation/screens/privacy_screen.dart';

Widget _app(String language, {double textScale = 1}) => MaterialApp(
  locale: Locale(language),
  supportedLocales: const [Locale('id'), Locale('en')],
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(textScale)),
    child: child!,
  ),
  home: const PrivacyScreen(),
);

void main() {
  test('the page names every server the app talks to', () {
    final hosts = <String>{};
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      if (file.path == _screenPath) continue;
      final code = file
          .readAsLinesSync()
          .where((line) => !line.trimLeft().startsWith('//'))
          .join('\n');
      for (final pattern in [
        RegExp(r"https?://([a-z0-9.-]+)"),
        RegExp(r"Uri\.https?\(\s*'([^']+)'"),
        RegExp(r"Host = '([^']+)'"),
      ]) {
        hosts.addAll(pattern.allMatches(code).map((m) => m.group(1)!));
      }
    }

    // Only recognised in old data and replaced by cdn.islamic.network; the
    // app never connects to it.
    hosts.remove('cdn.alquran.cloud');

    // The scan itself has to work before its result means anything.
    expect(
      hosts,
      containsAll([
        'photon.komoot.io',
        'cdn.islamic.network',
        'www.google.com',
      ]),
    );

    final page = File(_screenPath).readAsStringSync();
    for (final host in hosts) {
      expect(page, contains(host), reason: '$host is missing on the page');
    }
  });

  test('no analytics, advertising or crash reporting package is used', () {
    // The page says there are none.
    final packages = File('pubspec.lock').readAsStringSync();
    for (final name in [
      'firebase',
      'google_mobile_ads',
      'sentry',
      'crashlytics',
      'analytics',
      'appsflyer',
      'facebook',
      'mixpanel',
    ]) {
      expect(packages, isNot(contains(name)));
    }
  });

  testWidgets('says what stays and what leaves, in both languages', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_app('id'));
    await tester.pumpAndSettle();
    expect(find.text('Privasi dan data'), findsOneWidget);
    expect(find.text('TETAP DI HP INI'), findsOneWidget);
    expect(find.text('KELUAR DARI HP INI'), findsOneWidget);
    expect(find.textContaining('Ke: photon.komoot.io'), findsOneWidget);

    await tester.pumpWidget(_app('en'));
    await tester.pumpAndSettle();
    expect(find.text('Privacy and data'), findsOneWidget);
    expect(find.text('LEAVES THIS PHONE'), findsOneWidget);
    expect(find.textContaining('To: photon.komoot.io'), findsOneWidget);
  });

  testWidgets('fits a small phone with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_app('id', textScale: 1.6));
    await tester.pumpAndSettle();
    for (var i = 0; i < 12; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    expect(find.text('Berbagi dan file cadangan'), findsOneWidget);
  });
}
