import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/core/utils/sign_in_page.dart';
import 'package:solatify/features/settings/data/app_details.dart';
import 'package:solatify/features/settings/data/newest_version.dart';
import 'package:solatify/features/settings/presentation/widgets/update_tile.dart';
import 'package:solatify/features/settings/presentation/widgets/version_tile.dart';

import 'support/spoken.dart';

void main() {
  group('what the website answers', () {
    Future<String> ask(http.Response response) => fetchNewestVersion(
      client: MockClient((request) async {
        expect(request.url.toString(), 'https://solatify.my.id/version.json');
        return response;
      }),
    );

    test('a version', () async {
      expect(await ask(http.Response('{"version":"1.8.0"}', 200)), '1.8.0');
    });

    test('none while a release is not published yet', () {
      expect(
        ask(http.Response('{"version":null}', 200)),
        throwsFormatException,
      );
    });

    test('something else', () {
      expect(ask(http.Response('[]', 200)), throwsFormatException);
      expect(
        ask(http.Response('{"version":"1.8.0; x"}', 200)),
        throwsFormatException,
      );
      expect(
        ask(http.Response('{"version":"1.8.0"}', 500)),
        throwsA(isA<http.ClientException>()),
      );
    });

    test('the page of a Wi-Fi that wants a sign-in', () {
      expect(
        ask(
          http.Response(
            '<html></html>',
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          ),
        ),
        throwsA(isA<SignInPageException>()),
      );
    });

    test('the file is made by the website, from its download button', () {
      final route = File('solatify-website/src/app/version.json/route.ts');
      expect(
        route.readAsStringSync(),
        contains('version: release.published ? release.version : null'),
      );
    });
  });

  test('versions are compared by number', () {
    expect(isNewerVersion('1.8.0', own: '1.7.0'), isTrue);
    expect(isNewerVersion('1.10.0', own: '1.9.2'), isTrue);
    expect(isNewerVersion('2.0.0', own: '1.99.9'), isTrue);
    expect(isNewerVersion('1.7.1', own: '1.7.0'), isTrue);
    expect(isNewerVersion('1.7.0', own: '1.7.0'), isFalse);
    expect(isNewerVersion('1.6.9', own: '1.7.0'), isFalse);
    expect(isNewerVersion('1.7', own: '1.6.0'), isFalse);
    expect(isNewerVersion('1.7.0', own: ''), isFalse);
  });

  group('whether there is a row at all', () {
    Future<bool> looks({String? store}) async {
      PackageInfo.setMockInitialValues(
        appName: 'Solatify',
        packageName: 'com.solatify.app.solatify',
        version: '1.7.0',
        buildNumber: '12',
        buildSignature: '',
        installerStore: store,
      );
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(container.read(looksForUpdatesProvider), isFalse);
      await container.read(appDetailsProvider.future);
      return container.read(looksForUpdatesProvider);
    }

    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
    });
    tearDown(() => debugDefaultTargetPlatformOverride = null);

    test('for an APK', () async {
      expect(await looks(), isTrue);
      expect(await looks(store: 'com.google.android.packageinstaller'), isTrue);
    });

    test('not when the Play Store brings the updates', () async {
      expect(await looks(store: 'com.android.vending'), isFalse);
    });

    test('not on an iPhone', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      expect(await looks(), isFalse);
    });
  });

  group('the row', () {
    const launcher = 'plugins.flutter.io/url_launcher';
    late List<String> opened;

    Future<void> show(
      WidgetTester tester,
      Future<String> Function() newest, {
      String language = 'id',
    }) async {
      opened = [];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel(launcher),
        (call) async {
          if (call.method != 'launch') return true;
          opened.add((call.arguments as Map)['url'] as String);
          return true;
        },
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDetailsProvider.overrideWith(
              (ref) async =>
                  const AppDetails(version: '1.7.0 (12)', device: ''),
            ),
            newestVersionProvider.overrideWithValue(newest),
          ],
          child: MaterialApp(
            locale: Locale(language),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            theme: AppTheme.lightTheme,
            home: const Scaffold(body: UpdateTile()),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> tap(WidgetTester tester) async {
      await tester.tap(find.byType(UpdateTile));
      await tester.pumpAndSettle();
      expect(spokenFaults(tester), isEmpty);
    }

    testWidgets('asks nothing before a tap, and once per tap', (tester) async {
      var asked = 0;
      final answer = Completer<String>();
      await show(tester, () {
        asked++;
        return answer.future;
      });
      expect(asked, 0);
      expect(find.text('Cek versi terbaru'), findsOneWidget);
      await tap(tester);
      expect(find.text('Mengecek...'), findsOneWidget);
      await tap(tester);
      expect(asked, 1);
      answer.complete('1.7.0');
      await tester.pumpAndSettle();
      expect(find.text('Kamu sudah memakai versi terbaru.'), findsOneWidget);
      expect(opened, isEmpty);
    });

    testWidgets('a newer version leads to the website', (tester) async {
      await show(tester, () async => '1.8.0');
      await tap(tester);
      expect(find.text('Versi 1.8.0 sudah tersedia'), findsOneWidget);
      expect(opened, isEmpty);
      await tap(tester);
      expect(opened, ['https://solatify.my.id']);
    });

    testWidgets('an answer can be tried again', (tester) async {
      final answers = <Object>[
        const SocketException('Failed host lookup'),
        const SignInPageException(),
        TimeoutException(''),
        '1.8.0',
      ];
      await show(tester, () async {
        final next = answers.removeAt(0);
        if (next is String) return next;
        throw next as Exception;
      }, language: 'en');
      await tap(tester);
      expect(find.textContaining('No internet connection.'), findsOneWidget);
      await tap(tester);
      expect(find.textContaining('This Wi-Fi may ask'), findsOneWidget);
      await tap(tester);
      expect(find.textContaining('did not answer'), findsOneWidget);
      await tap(tester);
      expect(find.text('Version 1.8.0 is available'), findsOneWidget);
    });

    testWidgets('says the address when no browser opens', (tester) async {
      await show(tester, () async => '1.8.0');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel(launcher),
        (call) async => false,
      );
      await tap(tester);
      await tap(tester);
      expect(find.textContaining('Alamatnya solatify.my.id'), findsOneWidget);
    });
  });
}
