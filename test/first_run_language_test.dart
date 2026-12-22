import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/localization/first_run_language.dart';
import 'package:solatify/features/onboarding/presentation/screens/onboarding_screen.dart';
import 'package:solatify/features/settings/data/datasources/settings_local_data_source.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

void main() {
  test('phones of Indonesia start in Indonesian, all others in English', () {
    for (final phone in const [
      Locale('id', 'ID'),
      Locale('id'),
      Locale('ms', 'MY'),
      Locale('jv', 'ID'),
      // Many Indonesians keep their phone in English.
      Locale('en', 'ID'),
    ]) {
      expect(firstRunLanguage(phone), 'id', reason: '$phone');
    }
    for (final phone in const [
      Locale('en', 'GB'),
      Locale('en'),
      Locale('ar', 'SA'),
      Locale('tr', 'TR'),
      Locale('fr', 'SN'),
      Locale('ur', 'PK'),
    ]) {
      expect(firstRunLanguage(phone), 'en', reason: '$phone');
    }
  });

  group('saved settings', () {
    late Directory tempDir;
    late Box<dynamic> box;
    var phone = const Locale('en', 'GB');
    final source = SettingsLocalDataSourceImpl(phoneLocale: () => phone);

    setUp(() async {
      phone = const Locale('en', 'GB');
      tempDir = Directory.systemTemp.createTempSync('first_run_language_test');
      Hive.init(tempDir.path);
      box = await Hive.openBox<dynamic>('settings');
      await Hive.openBox<dynamic>('location_cache');
    });

    tearDown(() async {
      await Hive.close();
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    test('a new user gets the language of the phone', () {
      expect(source.getSettings().language, 'en');
      phone = const Locale('id', 'ID');
      expect(source.getSettings().language, 'id');
    });

    test('someone already using the app in Indonesian stays there', () async {
      await box.put('onboarding_completed', true);
      expect(source.getSettings().language, 'id');
    });

    test('finishing onboarding keeps its language for good', () async {
      await source.completeOnboarding();
      phone = const Locale('id', 'ID');
      expect(source.getSettings().language, 'en');
    });

    test('a choice beats the phone', () async {
      await source.updateLanguage('id');
      expect(source.getSettings().language, 'id');
      await source.completeOnboarding();
      expect(source.getSettings().language, 'id');
    });

    testWidgets('the first screen offers both languages', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          child: Consumer(
            builder: (_, ref, _) => MaterialApp(
              locale: Locale(ref.watch(settingsProvider).language),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: const OnboardingScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Welcome'), findsOneWidget);

      // Settings are written to a real file, outside the fake clock.
      await tester.runAsync(() async {
        await tester.tap(find.text('Indonesia'));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      expect(find.text('Selamat Datang'), findsOneWidget);
      expect(find.text('LANJUT'), findsOneWidget);
    });
  });
}
