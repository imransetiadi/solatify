import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/features/notifications/presentation/providers/notification_scheduler_provider.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

/// Android can start the app without its window. The native alarms cannot be
/// reached then, and the app used to plan a second set beside them: two
/// adhans at every prayer, until it was opened.
void main() {
  tzdata.initializeTimeZones();
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  const plugin = MethodChannel('dexterous.com/flutter/local_notifications');
  const alarms = MethodChannel('solatify/android_prayer_alarms');

  test('only the window plans the prayers', () async {
    await initializeDateFormatting();
    final folder = Directory.systemTemp.createTempSync('without_window');
    Hive.init(folder.path);
    final box = await Hive.openBox<dynamic>(HiveService.settingsBoxName);
    await box.put('onboarding_completed', true);
    await box.put('adhan_notifications_enabled', true);
    await Hive.openBox<dynamic>(HiveService.locationBoxName);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    FlutterLocalNotificationsPlatform.instance =
        AndroidFlutterLocalNotificationsPlugin();
    final asked = <String>[];
    messenger.setMockMethodCallHandler(plugin, (call) async {
      asked.add(call.method);
      return call.method == 'pendingNotificationRequests' ? <Object>[] : true;
    });
    addTearDown(() async {
      debugDefaultTargetPlatformOverride = null;
      messenger
        ..setMockMethodCallHandler(plugin, null)
        ..setMockMethodCallHandler(alarms, null);
      await Hive.close();
      folder.deleteSync(recursive: true);
    });

    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.listen(notificationSchedulerProvider, (_, _) {});
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(asked, contains('initialize'));
    expect(asked, isNot(contains('zonedSchedule')));
    expect(asked, isNot(contains('cancelAll')));

    // The user opens the app: the same engine gets a window.
    final synced = <Map<Object?, Object?>>[];
    messenger.setMockMethodCallHandler(alarms, (call) async {
      switch (call.method) {
        case 'getPendingPrayerAlarmIds':
          return <int>[1011];
        case 'syncPrayerAlarms':
          synced.add(call.arguments as Map<Object?, Object?>);
          return <int>[];
      }
      return true;
    });
    await container
        .read(notificationSchedulerProvider.notifier)
        .refreshSchedules(force: true);
    expect(synced.single['cancelIds'], [1011]);
    expect(synced.single['alarms'], hasLength(greaterThan(100)));
    expect(asked, isNot(contains('zonedSchedule')));
  });

  test('other apps cannot start the recitation service', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    final service = RegExp(
      r'<service\s+android:name="com\.ryanheise\.audioservice\.AudioService"'
      r'[^>]*>',
    ).firstMatch(manifest)![0]!;
    expect(service, contains('android:exported="false"'));
  });

  test('a second set of an older version goes away with the update', () {
    const own =
        'android/app/src/main/kotlin/com/solatify/app/solatify/notifications';
    final receiver = File('$own/PrayerAlarmBootReceiver.kt').readAsStringSync();
    expect(
      receiver.indexOf('removeSecondSetOfAlarms('),
      inExclusiveRange(0, receiver.indexOf('goAsync()')),
      reason: 'the package changes its list on the main thread too',
    );

    // The names it reads belong to the package, which may change them.
    final removal = File('$own/SecondSetOfAlarms.kt').readAsStringSync();
    final config =
        jsonDecode(File('.dart_tool/package_config.json').readAsStringSync())
            as Map<String, dynamic>;
    final root = Uri.parse(
      (config['packages'] as List<dynamic>)
              .cast<Map<String, dynamic>>()
              .singleWhere(
                (package) => package['name'] == 'flutter_local_notifications',
              )['rootUri']
          as String,
    );
    final package = Directory.fromUri(root).uri.resolve(
      'android/src/main/java/com/dexterous/flutterlocalnotifications/',
    );
    String java(String name) =>
        File.fromUri(package.resolve('$name.java')).readAsStringSync();
    expect(removal, contains('.ScheduledNotificationReceiver"'));
    expect(
      java('ScheduledNotificationReceiver'),
      contains('class ScheduledNotificationReceiver'),
    );
    expect(removal, contains('"scheduled_notifications"'));
    expect(
      java('FlutterLocalNotificationsPlugin'),
      contains('SCHEDULED_NOTIFICATIONS = "scheduled_notifications"'),
    );
    for (final field in [
      'Integer id',
      'String payload',
      'String scheduledDateTime',
      'String timeZoneName',
    ]) {
      expect(removal, contains('"${field.split(' ').last}"'));
      expect(java('models/NotificationDetails'), contains('public $field;'));
    }
  });
}
