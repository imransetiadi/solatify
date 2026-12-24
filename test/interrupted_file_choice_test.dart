import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/backup/backup_service.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/navigation/app_routes.dart';
import 'package:solatify/core/navigation/router.dart';
import 'package:solatify/core/navigation/start_page.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/settings/presentation/providers/backup_provider.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';
import 'package:solatify/main.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

const _plugin = MethodChannel('dexterous.com/flutter/local_notifications');
const _alarms = MethodChannel('solatify/android_prayer_alarms');

/// Android ended the app while the user chose a file, and starts it with
/// their choice.
void main() {
  tzdata.initializeTimeZones();
  late Directory tempDir;
  late List<String> asked;

  setUp(() async {
    await initializeDateFormatting();
    tempDir = Directory.systemTemp.createTempSync('interrupted_choice_');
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
          'getNotificationAppLaunchDetails' => null,
          _ => true,
        };
      })
      ..setMockMethodCallHandler(
        _alarms,
        (call) async => switch (call.method) {
          'getPendingPrayerAlarmIds' => <int>[],
          'cancelAllPrayerAlarms' => true,
          _ => null,
        },
      );
    goRouter.go(AppRoutes.splash);
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      ..setMockMethodCallHandler(_plugin, null)
      ..setMockMethodCallHandler(_alarms, null)
      ..setMockMethodCallHandler(filesChannel, null);
    await Hive.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  /// A backup of somebody in Istanbul.
  Future<Uint8List> backup() async {
    final settings = Hive.box<dynamic>(HiveService.settingsBoxName);
    final place = Hive.box<dynamic>(HiveService.locationBoxName);
    await settings.putAll({
      'onboarding_completed': true,
      'language': 'id',
      'calculation_method': 'Turkey',
      'adhan_notifications_enabled': true,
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
    return utf8.encode(file);
  }

  /// Starts the app as main() does, with [answer] from Android.
  Future<ProviderContainer> start(
    WidgetTester tester,
    Future<Object?> Function() answer, {
    required bool isSetUp,
    String? page,
  }) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final container = ProviderContainer(
      overrides: [quranAudioProvider.overrideWith((ref) => _SilentAudio())],
    );
    addTearDown(container.dispose);
    await tester.runAsync(() async {
      final settings = Hive.box<dynamic>(HiveService.settingsBoxName);
      await settings.put('language', 'id');
      if (isSetUp) await settings.put('onboarding_completed', true);
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(filesChannel, (call) {
          expect(call.method, 'takeLateAnswer');
          return answer();
        });
    await prepareStartPage(goRouter, container);
    if (page != null) goRouter.go(page);
    // The restore reads and writes files.
    await tester.runAsync(() async {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const SolatifyApp(),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 600));
    });
    // The pages never settle.
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    return container;
  }

  Future<void> end(WidgetTester tester, ProviderContainer app) async {
    await tester.pumpWidget(const SizedBox());
    app.dispose();
    await tester.pump(const Duration(seconds: 10));
    debugDefaultTargetPlatformOverride = null;
  }

  String location() => goRouter.routerDelegate.currentConfiguration.uri.path;

  testWidgets('the chosen backup is restored in Settings', (tester) async {
    final file = await tester.runAsync(backup);
    final app = await start(
      tester,
      () async => file,
      isSetUp: true,
      page: AppRoutes.settings,
    );
    expect(find.text('Data dipulihkan.'), findsOneWidget);
    expect(app.read(settingsProvider).calculationMethod, 'Turkey');
    expect(app.read(locationProvider).city, 'Istanbul');
    expect(location(), AppRoutes.settings);
    await end(tester, app);
  });

  testWidgets('the one chosen on the first step of the setup leads to Home', (
    tester,
  ) async {
    final file = await tester.runAsync(backup);
    final app = await start(tester, () async => file, isSetUp: false);
    expect(app.read(settingsProvider).onboardingCompleted, isTrue);
    expect(app.read(locationProvider).city, 'Istanbul');
    expect(location(), AppRoutes.home);
    expect(asked, contains('requestNotificationsPermission'));
    await end(tester, app);
  });

  testWidgets('a file that is no backup, or cannot be read, is told', (
    tester,
  ) async {
    for (final answer in <Future<Object?> Function()>[
      () async => utf8.encode('not JSON'),
      () async => throw PlatformException(code: 'not_read'),
    ]) {
      final app = await start(
        tester,
        answer,
        isSetUp: true,
        page: AppRoutes.settings,
      );
      expect(find.text('File itu tidak bisa dibaca.'), findsOneWidget);
      expect(app.read(settingsProvider).calculationMethod, isNot('Turkey'));
      await end(tester, app);
    }
  });

  testWidgets('a backup that was written counts as made', (tester) async {
    final app = await start(
      tester,
      () async => true,
      isSetUp: true,
      page: AppRoutes.settings,
    );
    expect(find.text('Cadangan sudah tersimpan.'), findsOneWidget);
    expect(app.read(backupProvider).last, isNotNull);
    await end(tester, app);
  });

  testWidgets('a backup that could not be written is told', (tester) async {
    final app = await start(
      tester,
      () async => throw PlatformException(code: 'not_written'),
      isSetUp: true,
      page: AppRoutes.settings,
    );
    expect(find.byType(SnackBar), findsOneWidget);
    expect(app.read(backupProvider).last, isNull);
    await end(tester, app);
  });

  testWidgets('without a choice, or after going back, nothing happens', (
    tester,
  ) async {
    for (final answer in [null, false]) {
      final app = await start(
        tester,
        () async => answer,
        isSetUp: true,
        page: AppRoutes.settings,
      );
      expect(find.byType(SnackBar), findsNothing);
      expect(app.read(backupProvider).last, isNull);
      await end(tester, app);
    }
  });
}

class _SilentAudio extends QuranAudioNotifier {
  _SilentAudio() : super.withoutPlayer(QuranAudioState());
}
