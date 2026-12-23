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
}
