import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/database/hive_constants.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/core/utils/sign_in_page.dart';
import 'package:solatify/features/mosque/data/mosque_remote_data_source.dart';
import 'package:solatify/features/mosque/presentation/screens/nearby_mosque_screen.dart';

typedef _Answer = Future<http.Response> Function(http.Request request);

/// A server that never answers.
Future<http.Response> _silence(http.Request _) =>
    Completer<http.Response>().future;

Future<http.Response> _signInPage(http.Request _) async => http.Response(
  '<html><body>Welcome to the hotel</body></html>',
  200,
  headers: {'content-type': 'text/html; charset=utf-8'},
);

void main() {
  group('searchNearby', () {
    late List<String> asked;

    /// What the search ended with, and after how many seconds.
    Future<(Object?, int)> search(WidgetTester tester, _Answer answer) async {
      asked = [];
      Object? end;
      var isOver = false;
      unawaited(
        MosqueRemoteDataSource(
              client: MockClient((request) {
                asked.add(request.url.host);
                return answer(request);
              }),
            )
            .searchNearby(latitude: -6.2088, longitude: 106.8456)
            .then<Object>((mosques) => mosques, onError: (Object e) => e)
            .then((result) {
              end = result;
              isOver = true;
            }),
      );
      var seconds = 0;
      await tester.pump();
      while (!isOver && seconds < 120) {
        await tester.pump(const Duration(seconds: 1));
        seconds++;
      }
      return (end, seconds);
    }

    testWidgets('servers that stay silent are asked once', (tester) async {
      final (error, seconds) = await search(tester, _silence);
      expect(error, isA<TimeoutException>());
      expect(seconds, lessThanOrEqualTo(38));
      expect(asked, hasLength(3 + 2));
    });

    testWidgets('a server that refuses is asked for a smaller radius', (
      tester,
    ) async {
      final (_, seconds) = await search(
        tester,
        (request) => request.url.host == 'overpass-api.de'
            ? Future.value(http.Response('busy', 504))
            : _silence(request),
      );
      expect(asked.where((host) => host == 'overpass-api.de'), hasLength(2));
      expect(asked, hasLength(3 + 2 + 1));
      expect(seconds, lessThanOrEqualTo(39));
    });

    testWidgets('the sign-in page of a Wi-Fi is told apart', (tester) async {
      final (error, _) = await search(tester, _signInPage);
      expect(error, isA<SignInPageException>());

      final (redirected, _) = await search(
        tester,
        (_) async => http.Response(
          '',
          302,
          headers: {'location': 'http://192.168.1.1/login'},
        ),
      );
      expect(redirected, isA<SignInPageException>());
    });
  });

  group('the page', () {
    setUp(() async {
      await initializeDateFormatting('id_ID', null);
      await initializeDateFormatting('en_US', null);
      for (final name in [
        HiveService.settingsBoxName,
        HiveService.locationBoxName,
        HiveConstants.mosqueCacheBox,
      ]) {
        await Hive.openBox<dynamic>(name, bytes: Uint8List(0));
      }
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('flutter.baseflow.com/geolocator'),
            (call) async => switch (call.method) {
              'isLocationServiceEnabled' => true,
              'checkPermission' => 2,
              'getCurrentPosition' => {
                'latitude': 1.3521,
                'longitude': 103.8198,
              },
              _ => null,
            },
          );
    });
    tearDown(Hive.close);

    Future<void> open(
      WidgetTester tester,
      _Answer answer, {
      String language = 'en',
    }) => http.runWithClient(() async {
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            locale: Locale(language),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: const NearbyMosqueScreen(),
          ),
        ),
      );
      for (var i = 0; i < 8; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
    }, () => MockClient(answer));

    testWidgets('says that it searches once the place is known', (
      tester,
    ) async {
      await open(tester, _silence);
      expect(find.textContaining('Checking device GPS'), findsNothing);
      expect(find.textContaining('Searching for mosques'), findsOneWidget);
      expect(find.text('GPS: 1.3521, 103.8198'), findsOneWidget);
      expect(find.textContaining('longer than usual'), findsNothing);

      await tester.pump(const Duration(seconds: 6));
      expect(
        find.textContaining('longer than usual, still searching'),
        findsOneWidget,
      );

      await tester.pump(const Duration(seconds: 34));
      await tester.pump();
      expect(find.textContaining('longer than usual'), findsNothing);
      expect(find.textContaining('Searching for mosques'), findsNothing);
      expect(find.textContaining('your connection is slow'), findsOneWidget);
    });

    testWidgets('a page that is left no longer waits', (tester) async {
      await open(tester, _silence);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 40));
      expect(tester.takeException(), isNull);
    });

    testWidgets('says what is wrong, in both languages', (tester) async {
      Future<http.Response> noInternet(http.Request _) =>
          throw const SocketException('Failed host lookup');
      Future<http.Response> wrongCertificate(http.Request _) =>
          throw const HandshakeException('CERTIFICATE_VERIFY_FAILED');
      for (final (answer, en, id) in <(_Answer, String, String)>[
        (noInternet, 'No internet connection', 'Tidak ada koneksi internet'),
        (_signInPage, 'Open your browser, sign in', 'Buka browser'),
        (wrongCertificate, 'Open your browser, sign in', 'Buka browser'),
      ]) {
        await open(tester, answer);
        expect(find.textContaining(en), findsOneWidget);
        await open(tester, answer, language: 'id');
        expect(find.textContaining(id), findsOneWidget);
      }
    });

    testWidgets('keeps the last results and says why they are not new', (
      tester,
    ) async {
      // The mosques are below the map.
      tester.view.physicalSize = const Size(1080, 4800);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await open(
        tester,
        (request) async => http.Response(
          jsonEncode({
            'features': [
              {
                'properties': {
                  'osm_type': 'N',
                  'osm_id': 1,
                  'name': 'Masjid Sultan',
                },
                'geometry': {
                  'coordinates': [103.82, 1.353],
                },
              },
            ],
          }),
          200,
        ),
      );
      expect(find.text('Masjid Sultan'), findsOneWidget);

      await open(tester, _signInPage);
      expect(find.text('Masjid Sultan'), findsOneWidget);
      expect(
        find.textContaining('sign in, then try again. Showing the last'),
        findsOneWidget,
      );
    });
  });
}
