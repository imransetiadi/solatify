import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/features/onboarding/presentation/screens/onboarding_screen.dart';

import 'support/cut_texts.dart';

/// The actions of each step stay in sight, however large the text is. When
/// they stood at the end of the card, somebody with large text saw only
/// "Skip", and went on without a city and without the adhan.
void main() {
  late Directory tempDir;

  setUpAll(loadPhoneFonts);

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('onboarding_actions_test');
    Hive.init(tempDir.path);
    await initializeDateFormatting('id_ID', null);
    await Hive.openBox<dynamic>('settings');
    await Hive.openBox<dynamic>('location_cache');
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  Future<void> open(WidgetTester tester, Size size, double textScale) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: phoneTheme(AppTheme.lightTheme),
          locale: const Locale('id'),
          supportedLocales: AppLocalizations.supportedLocales,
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
          home: const OnboardingScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  const steps = [
    (['Indonesia', 'English', 'Pulihkan dari cadangan'], 'LANJUT'),
    (
      ['Deteksi Lokasi Otomatis (GPS)', 'Pilih Kota Manual (Offline)'],
      'Lewati',
    ),
    (['Izinkan Notifikasi'], 'Lewati dahulu'),
    (<String>[], 'Masuk ke Beranda'),
  ];

  // 592: a phone of 360 x 640 without the bars of Android.
  for (final size in const [Size(360, 592), Size(411, 850), Size(800, 1232)]) {
    for (final textScale in [1.0, 1.3, 1.5]) {
      testWidgets(
        'actions in sight at ${size.width}x${size.height}, text x$textScale',
        (tester) async {
          await open(tester, size, textScale);
          for (final (actions, next) in steps) {
            for (final text in [...actions, next]) {
              expect(find.text(text).hitTestable(), findsOneWidget);
              final box = tester.getRect(find.text(text));
              expect(box.bottom, lessThanOrEqualTo(size.height), reason: text);
            }
            // Enough of the card is left to read what the step is about.
            expect(
              tester.getSize(find.byType(PageView)).height,
              greaterThan(200),
            );
            if (next != steps.last.$2) {
              await tester.tap(find.text(next));
              await tester.pumpAndSettle();
            }
          }
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  // Everybody, wherever they were, read "Current location: Jakarta" there.
  testWidgets('no place is called theirs before one was chosen', (
    tester,
  ) async {
    await open(tester, const Size(360, 780), 1);
    await tester.tap(find.text('LANJUT'));
    await tester.pumpAndSettle();
    expect(
      find.text('Selama belum dipilih, jadwalnya untuk Jakarta, Indonesia.'),
      findsOneWidget,
    );
  });

  testWidgets('a place chosen before is named', (tester) async {
    await tester.runAsync(
      () => Hive.box<dynamic>('location_cache').put('current', {
        'latitude': 51.5074,
        'longitude': -0.1278,
        'city': 'London',
        'country': 'United Kingdom',
        'timezone': 'Europe/London',
      }),
    );
    await open(tester, const Size(360, 780), 1);
    await tester.tap(find.text('LANJUT'));
    await tester.pumpAndSettle();
    expect(
      find.text('Lokasi saat ini: London, United Kingdom'),
      findsOneWidget,
    );
  });

  testWidgets('in a very low window the actions scroll with the card', (
    tester,
  ) async {
    await open(tester, const Size(640, 330), 1.5);
    for (final (actions, next) in steps) {
      for (final text in actions) {
        await tester.ensureVisible(find.text(text));
        await tester.pumpAndSettle();
        expect(find.text(text).hitTestable(), findsOneWidget);
      }
      if (next != steps.last.$2) {
        await tester.tap(find.text(next));
        await tester.pumpAndSettle();
      }
    }
    expect(tester.takeException(), isNull);
  });
}
