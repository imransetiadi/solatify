import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/backup/backup_service.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/navigation/app_routes.dart';
import 'package:solatify/features/onboarding/presentation/screens/onboarding_screen.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/settings/presentation/providers/backup_provider.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

const _plugin = MethodChannel('dexterous.com/flutter/local_notifications');
const _alarms = MethodChannel('solatify/android_prayer_alarms');
const _button = 'Pulihkan dari cadangan';

/// Somebody with a new phone and a backup used to answer all four steps, only
/// for the answers to be replaced by the file, which they had to look for at
/// the end of Settings.
void main() {
  tzdata.initializeTimeZones();
  late Directory tempDir;
  late List<String> asked;

  setUp(() async {
    await initializeDateFormatting();
    tempDir = Directory.systemTemp.createTempSync('restore_at_start_');
    Hive.init(tempDir.path);
    for (final name in BackupService.boxNames) {
      await Hive.openBox<dynamic>(name);
    }
    asked = [];
    FlutterLocalNotificationsPlatform.instance =
        AndroidFlutterLocalNotificationsPlugin();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      ..setMockMethodCallHandler(_plugin, (call) async {
        asked.add(call.method);
        return switch (call.method) {
          'pendingNotificationRequests' => <Object>[],
          'areNotificationsEnabled' => false,
          _ => true,
        };
      })
      ..setMockMethodCallHandler(_alarms, (call) async {
        return call.method == 'cancelAllPrayerAlarms' ? true : <int>[];
      });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      ..setMockMethodCallHandler(_plugin, null)
      ..setMockMethodCallHandler(_alarms, null);
    await Hive.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  /// A backup of somebody in Istanbul.
  Future<String> backup({required bool withAdhan}) async {
    final settings = Hive.box<dynamic>(HiveService.settingsBoxName);
    final place = Hive.box<dynamic>(HiveService.locationBoxName);
    await settings.putAll({
      'onboarding_completed': true,
      'language': 'id',
      'calculation_method': 'Turkey',
      'adhan_notifications_enabled': withAdhan,
    });
    await place.put('current', {
      'latitude': 41.0082,
      'longitude': 28.9784,
      'city': 'Istanbul',
      'country': 'Türkiye',
      'timezone': 'Europe/Istanbul',
    });
    final file = await const BackupService().export();
    await settings.clear();
    await place.clear();
    return file;
  }

  /// Taps the button on the first step; [file] is what the user chooses.
  Future<ProviderContainer> restore(WidgetTester tester, String? file) async {
    final container = ProviderContainer(
      overrides: [backupOpenerProvider.overrideWithValue(() async => file)],
    );
    addTearDown(container.dispose);
    final router = GoRouter(
      initialLocation: AppRoutes.onboarding,
      routes: [
        GoRoute(
          path: AppRoutes.onboarding,
          builder: (_, _) => const OnboardingScreen(),
        ),
        GoRoute(
          path: AppRoutes.home,
          builder: (_, _) => const Scaffold(body: Text('Beranda')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          locale: const Locale('id'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text(_button));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    return container;
  }

  /// The answers of the setup, and the one that only this phone can give.
  for (final withAdhan in [true, false]) {
    testWidgets('a backup ${withAdhan ? 'with' : 'without'} the adhan leads '
        'straight to Home', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final file = await tester.runAsync(() => backup(withAdhan: withAdhan));
      final app = await restore(tester, file);

      expect(find.text('Beranda'), findsOneWidget);
      expect(find.text('Data dipulihkan.'), findsOneWidget);
      expect(app.read(settingsProvider).calculationMethod, 'Turkey');
      expect(app.read(settingsProvider).adhanNotificationsEnabled, withAdhan);
      expect(app.read(locationProvider).city, 'Istanbul');
      expect(
        asked.where((method) => method == 'requestNotificationsPermission'),
        hasLength(withAdhan ? 1 : 0),
      );
      await tester.pumpWidget(const SizedBox());
      app.dispose();
      debugDefaultTargetPlatformOverride = null;
    });
  }

  testWidgets('without a file that can be used the setup goes on', (
    tester,
  ) async {
    await restore(tester, '{"app": "other"}');
    expect(find.text('File itu bukan cadangan Solatify.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text(_button).hitTestable(), findsOneWidget);
    expect(find.text('LANJUT').hitTestable(), findsOneWidget);
  });

  testWidgets('going back from the choice changes nothing', (tester) async {
    final app = await restore(tester, null);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text(_button).hitTestable(), findsOneWidget);
    expect(app.read(settingsProvider).onboardingCompleted, isFalse);
  });
}
