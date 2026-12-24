import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/settings/data/app_details.dart';
import 'package:solatify/features/settings/domain/entities/settings_state.dart';
import 'package:solatify/features/settings/presentation/widgets/version_tile.dart';

SettingsState _settings({Map<String, int> offsets = const {}}) => SettingsState(
  themeMode: ThemeMode.system,
  language: 'id',
  calculationMethod: 'Kemenag',
  onboardingCompleted: true,
  prayerOffsets: offsets,
  adhanNotificationsEnabled: false,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    PackageInfo.setMockInitialValues(
      appName: 'Solatify',
      packageName: 'com.solatify.app.solatify',
      version: '1.0.0',
      buildNumber: '4',
      buildSignature: '',
    );
    messenger.setMockMethodCallHandler(
      AppDetails.channel,
      (call) async => 'Android 14, Xiaomi 23021RAA2Y',
    );
  });

  tearDown(() => messenger.setMockMethodCallHandler(AppDetails.channel, null));

  test('the copied text says what decides the prayer times', () {
    final text = bugReportDetails(
      const AppLocalizations(Locale('id')),
      app: const AppDetails(version: '1.0.0 (4)', device: 'Android 14, Oppo'),
      settings: _settings(offsets: {'subuh': 2, 'dzuhur': 0, 'magrib': -1}),
      latitude: -5.1,
      placeTimezone: 'Asia/Makassar',
      phoneTimezone: 'Asia/Jakarta',
    );
    expect(text.split('\n'), [
      'Solatify 1.0.0 (4)',
      'Android 14, Oppo',
      'Bahasa: id',
      'Metode Perhitungan: Kemenag RI',
      startsWith('Perhitungan Ashar: Standar'),
      'Aturan Lintang Tinggi: Tengah malam',
      'Koreksi dalam menit: Subuh +2, Magrib -1',
      'Zona waktu jadwal: Asia/Makassar',
      'Zona waktu HP: Asia/Jakarta',
    ]);
  });

  test('Diyanet in the north has a rule of its own', () {
    String ruleAt(double latitude) => bugReportDetails(
      const AppLocalizations(Locale('en')),
      app: const AppDetails(version: '1.0.0 (4)', device: ''),
      settings: _settings().copyWith(calculationMethod: 'Turkey'),
      latitude: latitude,
      placeTimezone: 'Europe/Berlin',
      phoneTimezone: null,
    ).split('\n').firstWhere((line) => line.startsWith('High-Latitude'));
    expect(ruleAt(52.5), "High-Latitude Rule: Diyanet's own rule");
    expect(ruleAt(41), 'High-Latitude Rule: Middle of the night');
  });

  test('a phone that does not answer leaves its line out', () async {
    messenger.setMockMethodCallHandler(AppDetails.channel, null);
    final app = await AppDetails.load();
    expect((app.version, app.device), ('1.0.0 (4)', ''));
    final text = bugReportDetails(
      const AppLocalizations(Locale('en')),
      app: app,
      settings: _settings(),
      latitude: 51.5,
      placeTimezone: 'Europe/London',
      phoneTimezone: null,
    );
    expect(text, startsWith('Solatify 1.0.0 (4)\nLanguage: en\n'));
    expect(text, isNot(contains('phone')));
  });

  for (final (language, title) in [
    ('id', 'Versi 1.0.0 (4)'),
    ('en', 'Version 1.0.0 (4)'),
  ]) {
    testWidgets('a tap copies the details without the place ($language)', (
      tester,
    ) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            locale: Locale(language),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: const Scaffold(body: VersionTile()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text(title));
      await tester.pump();

      expect(copied, contains('Xiaomi 23021RAA2Y'));
      final place = container.read(locationProvider);
      expect(copied, isNot(contains(place.label)));
      expect(copied, isNot(contains(place.latitude.toStringAsFixed(1))));
      expect(find.byType(SnackBar), findsOneWidget);
    });
  }
}
