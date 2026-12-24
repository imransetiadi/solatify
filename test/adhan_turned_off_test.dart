import 'dart:async';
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
import 'package:solatify/features/settings/domain/entities/extra_reminder.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

/// Planning a month takes a slow phone a while. Whoever turns the adhan off in
/// the meantime must not hear it.
void main() {
  tzdata.initializeTimeZones();
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  const plugin = MethodChannel('dexterous.com/flutter/local_notifications');
  const alarms = MethodChannel('solatify/android_prayer_alarms');

  test('turned off while the days are being planned, no adhan stays', () async {
    await initializeDateFormatting();
    final folder = Directory.systemTemp.createTempSync('adhan_turned_off');
    Hive.init(folder.path);
    final box = await Hive.openBox<dynamic>(HiveService.settingsBoxName);
    await box.put('onboarding_completed', true);
    await box.put('adhan_notifications_enabled', true);
    await Hive.openBox<dynamic>(HiveService.locationBoxName);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    FlutterLocalNotificationsPlatform.instance =
        AndroidFlutterLocalNotificationsPlugin();

    Completer<void>? phoneAnswers;
    messenger.setMockMethodCallHandler(plugin, (call) async {
      if (call.method == 'areNotificationsEnabled') {
        await phoneAnswers?.future;
      }
      return call.method == 'pendingNotificationRequests' ? <Object>[] : true;
    });
    final planned = <int>{};
    messenger.setMockMethodCallHandler(alarms, (call) async {
      switch (call.method) {
        case 'getPendingPrayerAlarmIds':
          return planned.toList();
        case 'cancelAllPrayerAlarms':
          planned.clear();
          return null;
        case 'syncPrayerAlarms':
          final arguments = call.arguments as Map<Object?, Object?>;
          planned
            ..removeAll((arguments['cancelIds']! as List<Object?>).cast<int>())
            ..addAll([
              for (final alarm in arguments['alarms']! as List<Object?>)
                (alarm! as Map<Object?, Object?>)['id']! as int,
            ]);
          return <int>[];
      }
      return true;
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
    Future<void> settle() =>
        Future<void>.delayed(const Duration(milliseconds: 200));
    await settle();
    expect(planned, hasLength(greaterThan(100)));

    final settings = container.read(settingsProvider.notifier);
    phoneAnswers = Completer<void>();
    await settings.setExtraReminder(ExtraReminder.kahf, true);
    await settle();

    // As the switch in Settings does it.
    await container
        .read(notificationSchedulerProvider.notifier)
        .cancelAllNotifications();
    await settings.updateAdhanNotificationsEnabled(false);
    await settle();
    expect(planned, isEmpty);

    phoneAnswers.complete();
    await settle();
    expect(planned, isEmpty);

    // Turned on again, all of it is back.
    await settings.updateAdhanNotificationsEnabled(true);
    await settle();
    expect(planned, hasLength(greaterThan(100)));
  });
}
