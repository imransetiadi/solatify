import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/features/notifications/data/services/notification_service.dart';
import 'package:solatify/features/notifications/domain/entities/notification_history_entry.dart';
import 'package:solatify/features/notifications/domain/entities/prayer_notification_request.dart';
import 'package:solatify/features/notifications/domain/services/extra_reminder_planner.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tzdata.initializeTimeZones();

  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  const androidPrayerAlarmChannel = MethodChannel(
    'solatify/android_prayer_alarms',
  );
  final service = NotificationService();
  final capturedMethods = <MethodCall>[];
  final capturedNativeAlarmMethods = <MethodCall>[];

  test(
    'notification history entry serializes schedule and failure metadata',
    () {
      final entry = NotificationHistoryEntry(
        lastScheduledAt: DateTime(2026, 6, 18, 7),
        lastScheduledCount: 6,
        lastFailedAt: DateTime(2026, 6, 18, 8),
        lastFailedReason: 'permission denied',
        lastPermissionStatus: 'ready',
      );

      final restored = NotificationHistoryEntry.fromJson(entry.toJson());

      expect(restored.lastScheduledAt, DateTime(2026, 6, 18, 7));
      expect(restored.lastScheduledCount, 6);
      expect(restored.lastFailedAt, DateTime(2026, 6, 18, 8));
      expect(restored.lastFailedReason, 'permission denied');
      expect(restored.lastPermissionStatus, 'ready');
    },
  );

  test('notification service exposes history recording helpers', () {
    final source = File(
      'lib/features/notifications/data/services/notification_service.dart',
    ).readAsStringSync();

    expect(source, contains('recordScheduleSuccess'));
    expect(source, contains('recordScheduleFailure'));
    expect(source, contains('notification_history'));
  });

  setUp(() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    FlutterLocalNotificationsPlatform.instance =
        AndroidFlutterLocalNotificationsPlugin();
    capturedMethods.clear();
    capturedNativeAlarmMethods.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          capturedMethods.add(call);
          switch (call.method) {
            case 'initialize':
            case 'createNotificationChannel':
            case 'requestNotificationsPermission':
              return true;
            case 'requestExactAlarmsPermission':
              return false;
            case 'canScheduleExactNotifications':
              return false;
            case 'areNotificationsEnabled':
              return true;
            case 'pendingNotificationRequests':
              return [
                <String, dynamic>{
                  'id': 1,
                  'title': 'A',
                  'body': 'B',
                  'payload': 'C',
                },
                <String, dynamic>{
                  'id': 2,
                  'title': 'D',
                  'body': 'E',
                  'payload': 'F',
                },
              ];
            case 'zonedSchedule':
              return null;
            case 'show':
              return null;
            default:
              return null;
          }
        });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(androidPrayerAlarmChannel, (
          MethodCall call,
        ) async {
          capturedNativeAlarmMethods.add(call);
          if (call.method == 'getPendingPrayerAlarmIds') return <int>[];
          if (call.method == 'isIgnoringBatteryOptimizations') return true;
          if (call.method == 'openBatteryOptimizationSettings') return true;
          return false;
        });
  });

  tearDown(() async {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(androidPrayerAlarmChannel, null);
  });

  test(
    'initializes without requesting Android notification permission',
    () async {
      await service.init();

      expect(
        capturedMethods.where(
          (call) => call.method == 'requestNotificationsPermission',
        ),
        isEmpty,
      );
      expect(
        capturedMethods.where(
          (call) => call.method == 'requestExactAlarmsPermission',
        ),
        isEmpty,
      );
    },
  );

  test('falls back to inexact scheduling when exact alarm is denied', () async {
    await service.init();
    await service.schedulePrayerNotification(
      prayerKey: 'subuh',
      location: 'Jakarta, Indonesia',
      prayerTime: '04:30',
      notificationTime: DateTime.now().add(const Duration(minutes: 10)),
      timezoneName: 'Asia/Jakarta',
      notificationId: 1001,
    );

    final zonedSchedule = capturedMethods.lastWhere(
      (call) => call.method == 'zonedSchedule',
    );
    expect(
      zonedSchedule.arguments['platformSpecifics']['scheduleMode'],
      'inexactAllowWhileIdle',
    );
  });

  test('schedules prayer adzan in the selected prayer timezone', () async {
    await service.init();
    final makassar = tz.getLocation('Asia/Makassar');
    final prayerTime = tz.TZDateTime.now(
      makassar,
    ).add(const Duration(minutes: 10));

    await service.schedulePrayerNotification(
      prayerKey: 'dzuhur',
      location: 'Makassar, Indonesia',
      prayerTime: '12:00',
      notificationTime: prayerTime,
      timezoneName: 'Asia/Makassar',
      notificationId: 1002,
    );

    final zonedSchedule = capturedMethods.lastWhere(
      (call) => call.method == 'zonedSchedule',
    );
    expect(zonedSchedule.arguments['id'], 1002);
    expect(zonedSchedule.arguments['payload'], 'dzuhur');
    expect(zonedSchedule.arguments['timeZoneName'], 'Asia/Makassar');
    expect(
      zonedSchedule.arguments['scheduledDateTimeISO8601'],
      prayerTime.toIso8601String(),
    );
    expect(
      zonedSchedule.arguments['platformSpecifics']['channelId'],
      'prayer_times_adhan_channel',
    );
  });

  test(
    'can skip repeated exact-alarm capability refresh while batching',
    () async {
      await service.init();

      await service.schedulePrayerNotification(
        prayerKey: 'ashar',
        location: 'Jakarta, Indonesia',
        prayerTime: '15:20',
        notificationTime: DateTime.now().add(const Duration(minutes: 10)),
        timezoneName: 'Asia/Jakarta',
        notificationId: 1003,
        refreshExactAlarmCapability: false,
      );

      expect(
        capturedMethods.where(
          (call) => call.method == 'canScheduleExactNotifications',
        ),
        isEmpty,
      );
      expect(
        capturedMethods.where((call) => call.method == 'zonedSchedule'),
        hasLength(1),
      );
    },
  );

  test(
    'uses matching prayer notification channels across Flutter and native Android',
    () {
      final notificationService = File(
        'lib/features/notifications/data/services/notification_service.dart',
      ).readAsStringSync();
      final receiver = File(
        'android/app/src/main/kotlin/com/solatify/app/solatify/notifications/PrayerAlarmReceiver.kt',
      ).readAsStringSync();

      expect(
        notificationService,
        contains("_prayerChannelId = 'prayer_times_adhan_channel'"),
      );
      expect(receiver, contains('CHANNEL_ID = "prayer_times_adhan_channel"'));
      expect(
        receiver,
        contains('BEEP_CHANNEL_ID = "prayer_times_beep_channel"'),
      );
      expect(
        receiver,
        contains('SILENT_CHANNEL_ID = "prayer_times_silent_channel"'),
      );
      expect(receiver, contains('channelIdFor(soundMode)'));
      expect(receiver, contains('SOUND_MODE_BEEP'));
      expect(receiver, contains('SOUND_MODE_SILENT'));
      expect(notificationService, contains('deleteNotificationChannel'));
    },
  );

  test('native Android alarm model persists sound mode and reminder metadata', () {
    final mainActivity = File(
      'android/app/src/main/kotlin/com/solatify/app/solatify/MainActivity.kt',
    ).readAsStringSync();
    final scheduler = File(
      'android/app/src/main/kotlin/com/solatify/app/solatify/notifications/PrayerAlarmScheduler.kt',
    ).readAsStringSync();
    final receiver = File(
      'android/app/src/main/kotlin/com/solatify/app/solatify/notifications/PrayerAlarmReceiver.kt',
    ).readAsStringSync();

    expect(mainActivity, contains('fields["isReminder"] as? Boolean'));
    expect(mainActivity, contains('fields["soundMode"] as? String'));
    expect(scheduler, contains('EXTRA_IS_REMINDER'));
    expect(scheduler, contains('EXTRA_SOUND_MODE'));
    expect(scheduler, contains('.put("isReminder", isReminder)'));
    expect(scheduler, contains('.put("soundMode", soundMode)'));
    expect(
      receiver,
      contains('getBooleanExtra(PrayerAlarmScheduler.EXTRA_IS_REMINDER'),
    );
    expect(
      receiver,
      contains('getStringExtra(PrayerAlarmScheduler.EXTRA_SOUND_MODE)'),
    );
    expect(receiver, contains('soundMode == SOUND_MODE_ADHAN && !isReminder'));
    // The full adhan comes from the playback service; the notification is
    // silenced then, so the adhan does not play twice.
    expect(receiver, contains('.setSilent(true)'));
  });

  test('a prayer alarm delivered late does not call the adhan', () {
    final receiver = File(
      'android/app/src/main/kotlin/com/solatify/app/solatify/notifications/PrayerAlarmReceiver.kt',
    ).readAsStringSync();

    expect(receiver, contains('PrayerAlarmScheduler.EXTRA_SCHEDULED_AT'));
    expect(receiver, contains('MAX_LATE_SOUND = 15 * MINUTE'));
    expect(receiver, contains('MAX_LATE_NOTIFICATION = 65 * MINUTE'));
    expect(receiver, contains('MAX_LATE_REMINDER = 5 * MINUTE'));
    // Too late is decided before a notification or the adhan can start.
    expect(
      receiver.indexOf('Dropped prayer alarm'),
      lessThan(
        receiver.indexOf('startAdhanPlayback(context, intent, isEnglish'),
      ),
    );
    expect(
      receiver,
      contains('lateMillis > MAX_LATE_SOUND -> SOUND_MODE_SILENT'),
    );
  });

  test(
    'uses native Android alarm scheduler for prayer notifications',
    () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(androidPrayerAlarmChannel, (
            MethodCall call,
          ) async {
            capturedNativeAlarmMethods.add(call);
            return true;
          });

      await service.init();
      final scheduledAt = DateTime.now().add(const Duration(minutes: 10));

      await service.schedulePrayerNotification(
        prayerKey: 'isya',
        location: 'Jakarta, Indonesia',
        prayerTime: '19:15',
        notificationTime: scheduledAt,
        timezoneName: 'Asia/Jakarta',
        notificationId: 1005,
      );

      expect(capturedNativeAlarmMethods, hasLength(1));
      expect(capturedNativeAlarmMethods.single.method, 'schedulePrayerAlarm');
      expect(capturedNativeAlarmMethods.single.arguments['id'], 1005);
      expect(capturedNativeAlarmMethods.single.arguments['prayerKey'], 'isya');
      expect(capturedNativeAlarmMethods.single.arguments['soundMode'], 'adhan');
      expect(
        capturedNativeAlarmMethods.single.arguments['isReminder'],
        isFalse,
      );
      expect(
        capturedNativeAlarmMethods.single.arguments['title'],
        'Waktu Isya - Jakarta',
      );
      expect(
        capturedMethods.where((call) => call.method == 'zonedSchedule'),
        isEmpty,
      );
      expect(
        capturedMethods.where((call) => call.method == 'cancel'),
        hasLength(1),
      );
    },
  );

  group('a whole plan for Android', () {
    final prayerTime = tz.TZDateTime(
      tz.getLocation('Asia/Jakarta'),
      2027,
      1,
      7,
      11,
      55,
    );
    PrayerNotificationRequest request(int id, {int? minutesBefore}) =>
        PrayerNotificationRequest(
          prayerKey: 'dzuhur',
          prayerTime: prayerTime,
          notificationTime: prayerTime.subtract(
            Duration(minutes: minutesBefore ?? 0),
          ),
          notificationId: id,
          isReminder: minutesBefore != null,
        );

    Future<List<PrayerNotificationRequest>?> sync(Object? answer) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(androidPrayerAlarmChannel, (call) async {
            capturedNativeAlarmMethods.add(call);
            return answer;
          });
      await service.init();
      return service.syncAndroidPrayerAlarms(
        uses24Hours: true,
        cancelIds: [1, 1003],
        requests: [request(1002), request(5002, minutesBefore: 10)],
        location: 'Jakarta',
        timezoneName: 'Asia/Jakarta',
        soundMode: 'adhan',
        isEnglish: false,
        detailOf: (_) => null,
      );
    }

    test('goes there in one call', () async {
      expect(await sync(<int>[]), isEmpty);

      final call = capturedNativeAlarmMethods.single;
      expect(call.method, 'syncPrayerAlarms');
      expect(call.arguments['cancelIds'], [1, 1003]);
      // For the notice when the phone is in another time zone.
      expect(call.arguments['city'], 'Jakarta');
      expect(call.arguments['timezone'], 'Asia/Jakarta');
      final [adhan, reminder] = call.arguments['alarms'] as List;
      expect(adhan, {
        'id': 1002,
        'prayerKey': 'dzuhur',
        'title': 'Waktu Dzuhur - Jakarta',
        'body': adhan['body'],
        'scheduledAtMillis': prayerTime.millisecondsSinceEpoch,
        'isReminder': false,
        'soundMode': 'adhan',
        'language': 'id',
      });
      expect(adhan['body'], contains('11:55'));
      expect(reminder['isReminder'], isTrue);
      expect(reminder['title'], contains('10 menit'));
    });

    test('clears what the plugin still has of it, and nothing else', () async {
      await sync(<int>[]);
      // The plugin holds the ids 1 and 2.
      final cancelled = capturedMethods.where((c) => c.method == 'cancel');
      expect(cancelled.single.arguments['id'], 1);
    });

    test('names the ones Android did not take', () async {
      final left = await sync(<int>[5002]);
      expect(left!.single.notificationId, 5002);
    });

    test(
      'a fast is tomorrow in the evening and today after midnight',
      () async {
        final service = NotificationService();
        Future<List<String>> bodies(
          String zone,
          List<DateTime> comeAt, {
          required bool isEnglish,
        }) async {
          capturedNativeAlarmMethods.clear();
          final city = tz.getLocation(zone);
          await sync(<int>[]);
          capturedNativeAlarmMethods.clear();
          await service.syncAndroidPrayerAlarms(
            uses24Hours: true,
            cancelIds: const [],
            requests: [
              for (final (index, at) in comeAt.indexed)
                PrayerNotificationRequest(
                  prayerKey: mondayFastKey,
                  prayerTime: tz.TZDateTime(city, 2027, 6, 14, 1, 20),
                  notificationTime: at,
                  notificationId: 7004 + index * 10,
                  isReminder: true,
                ),
            ],
            location: 'Trondheim',
            timezoneName: zone,
            soundMode: 'adhan',
            isEnglish: isEnglish,
            detailOf: (_) => null,
          );
          final alarms =
              capturedNativeAlarmMethods.single.arguments['alarms'] as List;
          return [for (final alarm in alarms) '${alarm['body']}'];
        }

        final oslo = tz.getLocation('Europe/Oslo');
        // In UTC, two hours behind, it is Sunday evening both times.
        final evening = tz.TZDateTime(oslo, 2027, 6, 13, 23, 55).toUtc();
        final night = tz.TZDateTime(oslo, 2027, 6, 14, 0, 7).toUtc();
        final noon = tz.TZDateTime(oslo, 2027, 1, 24, 11, 50).toUtc();
        final indonesian = await bodies('Europe/Oslo', [
          evening,
          night,
          noon,
        ], isEnglish: false);
        expect(indonesian[0], startsWith('Besok Senin. '));
        expect(indonesian[1], startsWith('Hari ini Senin. '));
        expect(indonesian[2], startsWith('Besok Senin. '));
        final english = await bodies('Europe/Oslo', [
          evening,
          night,
        ], isEnglish: true);
        expect(english[0], startsWith('Tomorrow is Monday. '));
        expect(english[1], startsWith('Today is Monday. '));
      },
    );

    test('is scheduled one by one without the native side', () async {
      expect(await sync(null), isNull);
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      expect(await sync(<int>[]), isNull);
    });
  });

  test(
    'passes sound mode and reminder metadata to native Android scheduler',
    () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(androidPrayerAlarmChannel, (
            MethodCall call,
          ) async {
            capturedNativeAlarmMethods.add(call);
            return true;
          });

      await service.init();

      await service.schedulePrayerNotification(
        prayerKey: 'subuh',
        location: 'Jakarta, Indonesia',
        prayerTime: '04:30',
        notificationTime: DateTime.now().add(const Duration(minutes: 10)),
        timezoneName: 'Asia/Jakarta',
        notificationId: 3001,
        isReminder: true,
        soundMode: 'silent',
      );

      expect(capturedNativeAlarmMethods.single.method, 'schedulePrayerAlarm');
      expect(
        capturedNativeAlarmMethods.single.arguments['soundMode'],
        'silent',
      );
      expect(capturedNativeAlarmMethods.single.arguments['isReminder'], isTrue);
    },
  );

  test(
    'uses exact scheduling when Android reports exact notifications allowed',
    () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
            capturedMethods.add(call);
            switch (call.method) {
              case 'initialize':
              case 'createNotificationChannel':
              case 'requestNotificationsPermission':
                return true;
              case 'requestExactAlarmsPermission':
                return false;
              case 'canScheduleExactNotifications':
              case 'areNotificationsEnabled':
                return true;
              case 'zonedSchedule':
                return null;
              default:
                return null;
            }
          });

      await service.init();
      await service.schedulePrayerNotification(
        prayerKey: 'ashar',
        location: 'Jakarta, Indonesia',
        prayerTime: '15:20',
        notificationTime: DateTime.now().add(const Duration(minutes: 10)),
        timezoneName: 'Asia/Jakarta',
        notificationId: 1003,
      );

      final zonedSchedule = capturedMethods.lastWhere(
        (call) => call.method == 'zonedSchedule',
      );
      expect(
        zonedSchedule.arguments['platformSpecifics']['scheduleMode'],
        'exactAllowWhileIdle',
      );
    },
  );

  test('uses lightweight beep channel for beep notification mode', () async {
    await service.init();

    await service.schedulePrayerNotification(
      prayerKey: 'dzuhur',
      location: 'Jakarta, Indonesia',
      prayerTime: '12:00',
      notificationTime: DateTime.now().add(const Duration(minutes: 10)),
      timezoneName: 'Asia/Jakarta',
      notificationId: 1102,
      soundMode: 'beep',
    );

    final zonedSchedule = capturedMethods.lastWhere(
      (call) => call.method == 'zonedSchedule',
    );
    expect(
      zonedSchedule.arguments['platformSpecifics']['channelId'],
      'prayer_times_beep_channel',
    );
    expect(zonedSchedule.arguments['platformSpecifics']['playSound'], isTrue);
  });

  test(
    'the question about a prayer hands over the day it asks about',
    () async {
      await service.init();
      for (final prayerKey in ['belum_isya', 'isya']) {
        await service.schedulePrayerNotification(
          prayerKey: prayerKey,
          location: 'London, United Kingdom',
          prayerTime: '00:58',
          notificationTime: DateTime.now().add(const Duration(minutes: 10)),
          timezoneName: 'Europe/London',
          notificationId: 8995,
          isReminder: true,
          logDate: DateTime(2027, 6, 20),
        );
      }

      expect(
        [
          for (final call in capturedMethods)
            if (call.method == 'zonedSchedule') call.arguments['payload'],
        ],
        ['belum_isya/2027-06-20', 'isya'],
      );
    },
  );

  test('disables sound for silent notification mode', () async {
    await service.init();

    await service.schedulePrayerNotification(
      prayerKey: 'ashar',
      location: 'Jakarta, Indonesia',
      prayerTime: '15:20',
      notificationTime: DateTime.now().add(const Duration(minutes: 10)),
      timezoneName: 'Asia/Jakarta',
      notificationId: 1103,
      soundMode: 'silent',
    );

    final zonedSchedule = capturedMethods.lastWhere(
      (call) => call.method == 'zonedSchedule',
    );
    expect(
      zonedSchedule.arguments['platformSpecifics']['channelId'],
      'prayer_times_silent_channel',
    );
    expect(zonedSchedule.arguments['platformSpecifics']['playSound'], isFalse);
  });

  test(
    'retries prayer scheduling inexactly when exact scheduling is rejected',
    () async {
      var zonedScheduleAttempts = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
            capturedMethods.add(call);
            switch (call.method) {
              case 'initialize':
              case 'createNotificationChannel':
              case 'requestNotificationsPermission':
                return true;
              case 'requestExactAlarmsPermission':
              case 'canScheduleExactNotifications':
              case 'areNotificationsEnabled':
                return true;
              case 'zonedSchedule':
                zonedScheduleAttempts++;
                if (zonedScheduleAttempts == 1) {
                  throw PlatformException(
                    code: 'exact_alarms_not_permitted',
                    message: 'Exact alarms are not permitted',
                  );
                }
                return null;
              default:
                return null;
            }
          });

      await service.init();
      await service.schedulePrayerNotification(
        prayerKey: 'magrib',
        location: 'Jakarta, Indonesia',
        prayerTime: '18:00',
        notificationTime: DateTime.now().add(const Duration(minutes: 10)),
        timezoneName: 'Asia/Jakarta',
        notificationId: 1004,
      );

      final scheduleModes = capturedMethods
          .where((call) => call.method == 'zonedSchedule')
          .map((call) => call.arguments['platformSpecifics']['scheduleMode'])
          .toList();
      expect(scheduleModes, ['exactAllowWhileIdle', 'inexactAllowWhileIdle']);
    },
  );

  group('what keeps the adhan quiet', () {
    late bool notificationsAllowed;
    late List<Map<String, dynamic>> categories;

    setUp(() {
      notificationsAllowed = true;
      categories = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
            capturedMethods.add(call);
            return switch (call.method) {
              'requestNotificationsPermission' ||
              'areNotificationsEnabled' => notificationsAllowed,
              'requestExactAlarmsPermission' ||
              'canScheduleExactNotifications' ||
              'initialize' => true,
              'getNotificationChannels' => categories,
              _ => null,
            };
          });
    });

    bool askedForExactAlarms() => capturedMethods.any(
      (call) => call.method == 'requestExactAlarmsPermission',
    );

    test('after a no to notifications no other question follows', () async {
      notificationsAllowed = false;
      await service.requestAndroidPermissions();
      expect(askedForExactAlarms(), isFalse);

      notificationsAllowed = true;
      await service.requestAndroidPermissions();
      expect(askedForExactAlarms(), isTrue);
    });

    test('only the category of the chosen sound counts', () async {
      Map<String, dynamic> category(String id, Importance importance) => {
        'id': id,
        'name': id,
        'description': null,
        'groupId': null,
        'showBadge': true,
        'importance': importance.value,
        'bypassDnd': false,
        'playSound': true,
        'enableLights': true,
        'enableVibration': true,
        'vibrationPattern': null,
        'ledColor': 0,
        'audioAttributesUsage': 4,
      };
      categories = [
        category('prayer_times_adhan_channel', Importance.none),
        category('prayer_times_beep_channel', Importance.max),
      ];
      expect(await service.isPrayerCategoryOff('adhan'), isTrue);
      expect(await service.isPrayerCategoryOff('beep'), isFalse);
      expect(await service.isPrayerCategoryOff('silent'), isFalse);
    });
  });

  test('Android rings on time without a step of the user', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();

    // Android 14 leaves SCHEDULE_EXACT_ALARM off on a new install; without it
    // the adhan came an hour late and silent.
    expect(manifest, contains('android.permission.USE_EXACT_ALARM'));
    expect(
      manifest,
      contains(RegExp(r'SCHEDULE_EXACT_ALARM"\s+android:maxSdkVersion="32"')),
    );
    // Restricted by Google Play and not needed: alarms use setAlarmClock.
    expect(
      manifest,
      isNot(
        contains('android.permission.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS'),
      ),
    );
  });

  test('Android back is routed through Flutter (PopScope)', () {
    // With targetSdk 36, predictive back on Android 16+ otherwise bypasses
    // the shell's PopScope and closes the app from any tab.
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    expect(manifest, contains('android:enableOnBackInvokedCallback="false"'));
  });

  test('flutter_local_notifications receivers are not exported', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    for (final receiver in [
      'ScheduledNotificationReceiver',
      'ScheduledNotificationBootReceiver',
      'ActionBroadcastReceiver',
    ]) {
      final start = manifest.indexOf('flutterlocalnotifications.$receiver"');
      expect(start, isNonNegative, reason: receiver);
      final declaration = manifest.substring(start, start + 120);
      expect(
        declaration,
        contains('android:exported="false"'),
        reason: receiver,
      );
    }
  });

  test('Android manifest declares native prayer alarm receivers', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();

    expect(manifest, contains('.notifications.PrayerAlarmReceiver'));
    expect(manifest, contains('.notifications.PrayerAlarmBootReceiver'));
    expect(manifest, contains('android.intent.action.BOOT_COMPLETED'));
    expect(manifest, contains('android.intent.action.MY_PACKAGE_REPLACED'));
  });

  test('Android manifest declares adhan playback foreground service', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();

    expect(manifest, contains('android.permission.FOREGROUND_SERVICE'));
    expect(
      manifest,
      contains('android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK'),
    );
    expect(manifest, contains('.service.AdhanPlaybackService'));
    expect(manifest, contains('android:foregroundServiceType="mediaPlayback"'));
  });

  test('Android host can open app notification settings', () {
    final mainActivity = File(
      'android/app/src/main/kotlin/com/solatify/app/solatify/MainActivity.kt',
    ).readAsStringSync();
    final notificationService = File(
      'lib/features/notifications/data/services/notification_service.dart',
    ).readAsStringSync();

    expect(mainActivity, contains('openNotificationSettings'));
    expect(mainActivity, contains('Settings.ACTION_APP_NOTIFICATION_SETTINGS'));
    expect(notificationService, contains('openAndroidNotificationSettings'));
  });

  test('settings notification toggle only opens Android settings', () {
    final settingsScreen = File(
      'lib/features/settings/presentation/screens/settings_screen.dart',
    ).readAsStringSync();

    expect(settingsScreen, contains('openPlatformNotificationSettings'));
    expect(settingsScreen, isNot(contains('requestAndroidPermissions')));
  });

  test('settings exposes notification reliability shortcuts', () {
    final settingsScreen = File(
      'lib/features/settings/presentation/screens/settings_screen.dart',
    ).readAsStringSync();
    final notificationService = File(
      'lib/features/notifications/data/services/notification_service.dart',
    ).readAsStringSync();

    expect(settingsScreen, contains('notificationReliability'));
    expect(settingsScreen, contains('forceStopWarningMessage'));
    expect(settingsScreen, contains('openPlatformNotificationSettings'));
    expect(settingsScreen, contains('openAndroidBatteryOptimizationSettings'));
    expect(notificationService, contains('openAndroidExactAlarmSettings'));
  });

  test(
    'settings exposes direct test notification action instead of health center entry',
    () {
      final settingsScreen = File(
        'lib/features/settings/presentation/screens/settings_screen.dart',
      ).readAsStringSync();

      expect(settingsScreen, contains('sendTestNotificationTitle'));
      expect(settingsScreen, contains('_sendTestNotification'));
      expect(
        settingsScreen,
        contains('defaultTargetPlatform == TargetPlatform.iOS'),
      );
      expect(settingsScreen, contains('requestIosPermissions'));
      expect(settingsScreen, contains('openPlatformNotificationSettings'));
      expect(settingsScreen, contains('sendTestNotificationInProgress'));
      expect(settingsScreen, contains('showTestNotification'));
      expect(settingsScreen, contains('refreshSchedules(force: true)'));
      expect(settingsScreen, isNot(contains('notificationHealthEntryTitle')));
      expect(settingsScreen, isNot(contains('AppRoutes.notificationHealth')));
    },
  );

  test('notification health is checked again after returning to the app', () {
    final healthScreen = File(
      'lib/features/settings/presentation/screens/notification_health_screen.dart',
    ).readAsStringSync();

    expect(healthScreen, contains('didChangeAppLifecycleState'));
    expect(healthScreen, contains('AppLifecycleState.resumed'));
    expect(healthScreen, contains('_refreshHealth'));
  });

  test('iOS notification permission is requested before opening settings', () {
    final notificationService = File(
      'lib/features/notifications/data/services/notification_service.dart',
    ).readAsStringSync();
    final settingsScreen = File(
      'lib/features/settings/presentation/screens/settings_screen.dart',
    ).readAsStringSync();
    final appDelegate = File('ios/Runner/AppDelegate.swift').readAsStringSync();

    expect(notificationService, contains('requestAlertPermission: false'));
    expect(notificationService, contains('requestIosPermissions'));
    expect(notificationService, contains('requestNotificationPermissions'));
    expect(notificationService, contains('areNotificationsEnabled'));
    expect(notificationService, contains('showTestNotification'));
    expect(notificationService, contains('requestPermissions('));
    expect(notificationService, contains('alert: true'));
    expect(notificationService, contains('badge: true'));
    expect(notificationService, contains('sound: true'));
    expect(
      notificationService,
      contains('Skipping iOS prayer schedule; notification denied.'),
    );
    expect(settingsScreen, contains('requestIosPermissions'));
    expect(notificationService, contains('openIosNotificationSettings'));
    expect(
      appDelegate,
      contains('UNUserNotificationCenter.current().delegate'),
    );
    expect(appDelegate, contains('willPresent notification'));
    expect(appDelegate, contains('.banner'));
    expect(appDelegate, contains('registerIosSettingsChannel'));
    expect(
      appDelegate,
      contains('registrar(forPlugin: "SolatifyIosSettings")'),
    );
    expect(appDelegate, contains('requestNotificationPermissions'));
    expect(appDelegate, contains('areNotificationsEnabled'));
    expect(appDelegate, contains('showTestNotification'));
    expect(appDelegate, contains('openNotificationSettings'));
    expect(appDelegate, contains('UIApplication.openSettingsURLString'));
  });

  test('prayer notification tap opens Solatify schedule screen', () {
    final notificationService = File(
      'lib/features/notifications/data/services/notification_service.dart',
    ).readAsStringSync();
    final receiver = File(
      'android/app/src/main/kotlin/com/solatify/app/solatify/notifications/PrayerAlarmReceiver.kt',
    ).readAsStringSync();

    expect(notificationService, contains('goRouter.go(notificationRoute('));
    expect(receiver, contains('.setContentIntent('));
    expect(receiver, contains('buildContentIntent'));
  });

  test('Adhan playback notification declares stop action', () {
    final service = File(
      'android/app/src/main/kotlin/com/solatify/app/solatify/service/AdhanPlaybackService.kt',
    ).readAsStringSync();

    expect(service, contains('ACTION_STOP_ADHAN'));
    expect(service, contains('.addAction'));
    expect(service, contains('"Berhenti"'));
    expect(service, contains('stopSelf()'));
  });

  test('iOS prayer notifications use a short bundled adhan sound', () {
    final notificationService = File(
      'lib/features/notifications/data/services/notification_service.dart',
    ).readAsStringSync();
    final xcodeProject = File(
      'ios/Runner.xcodeproj/project.pbxproj',
    ).readAsStringSync();
    final adhanSound = File('ios/Runner/adhan_short.caf');

    expect(notificationService, contains('presentSound: true'));
    expect(notificationService, contains(": 'adhan_short.caf'"));
    expect(notificationService, isNot(contains("sound: 'adhan.caf'")));
    expect(xcodeProject, contains('adhan_short.caf in Resources'));
    expect(adhanSound.existsSync(), isTrue);
    expect(adhanSound.lengthSync(), greaterThan(0));
    // 29 s of 8-bit 22.05 kHz mono: just under iOS's 30 s sound limit.
    expect(adhanSound.lengthSync(), lessThan(700 * 1000));
  });

  group('notification text', () {
    test('reminders say the prayer is coming, not that it has started', () {
      final title = NotificationService.getNotificationTitle(
        'dzuhur',
        'Bekasi',
        reminderMinutes: 10,
      );
      final body = NotificationService.getNotificationMessage(
        'dzuhur',
        'Bekasi',
        '11:36',
        reminderMinutes: 10,
      );
      expect(title, 'Dzuhur 10 menit lagi - Bekasi');
      expect(body, isNot(contains('Telah masuk')));
      expect(body, contains('11:36'));
    });

    test('on Friday the Dhuhr notification also names Jumuah', () {
      expect(
        NotificationService.getNotificationTitle(
          'dzuhur',
          'Bekasi',
          isFriday: true,
        ),
        'Waktu Dzuhur (Jumat) - Bekasi',
      );
      expect(
        NotificationService.getNotificationMessage(
          'dzuhur',
          'Bekasi',
          '11:50',
          isFriday: true,
          isEnglish: true,
        ),
        contains('Jumu\'ah'),
      );
      // Other prayers on a Friday are unchanged.
      expect(
        NotificationService.getNotificationTitle(
          'ashar',
          'Bekasi',
          isFriday: true,
        ),
        'Waktu Ashar - Bekasi',
      );
    });

    test('English users get English text', () {
      expect(
        NotificationService.getNotificationTitle(
          'subuh',
          'Bekasi',
          isEnglish: true,
        ),
        'Fajr time - Bekasi',
      );
      expect(
        NotificationService.getNotificationTitle(
          'isya',
          'Bekasi',
          isEnglish: true,
          reminderMinutes: 15,
        ),
        'Isha in 15 min - Bekasi',
      );
      expect(
        NotificationService.getNotificationMessage(
          'magrib',
          'Bekasi',
          '17:50',
          isEnglish: true,
        ),
        startsWith('It is now time for Maghrib in Bekasi (17:50).'),
      );
    });
  });

  test('iOS adhan notifications are marked for full in-app playback', () {
    final notificationService = File(
      'lib/features/notifications/data/services/notification_service.dart',
    ).readAsStringSync();
    final appDelegate = File('ios/Runner/AppDelegate.swift').readAsStringSync();

    expect(NotificationService.iosAdhanThreadIdentifier, 'solatify.adhan');
    expect(
      notificationService,
      // Reminders never use the adhan (sound or full playback).
      contains("isReminder && soundMode == 'adhan' ? 'beep' : soundMode"),
    );
    expect(appDelegate, contains('adhanThreadIdentifier = "solatify.adhan"'));
    expect(
      appDelegate,
      contains('forResource: recording, withExtension: "mp3"'),
    );
    expect(
      appDelegate,
      contains('super.userNotificationCenter(center, didReceive: response'),
    );
  });

  test('reports pending notification count from the platform API', () async {
    final count = await service.getPendingNotificationsCount();

    expect(count, 2);
    expect(capturedMethods.last.method, 'pendingNotificationRequests');
  });

  test(
    'cancels stale prayer notifications on native Android and plugin',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;

      await service.cancelNotification(1004);

      expect(
        capturedNativeAlarmMethods.any(
          (call) =>
              call.method == 'cancelPrayerAlarm' &&
              call.arguments['id'] == 1004,
        ),
        isTrue,
      );
      expect(
        capturedMethods.any(
          (call) => call.method == 'cancel' && call.arguments['id'] == 1004,
        ),
        isTrue,
      );
    },
  );

  test('reports ready readiness when permissions are available', () async {
    final readiness = NotificationReadiness.ready();

    expect(readiness.status, NotificationReadinessStatus.ready);
    expect(readiness.title, 'Notifikasi aktif');
    expect(readiness.needsPermissionAction, isFalse);
    expect(readiness.canSendTestNotification, isTrue);
  });

  test(
    'reports notification permission action when permission is denied',
    () async {
      final readiness = NotificationReadiness.needsNotificationPermission();

      expect(
        readiness.status,
        NotificationReadinessStatus.needsNotificationPermission,
      );
      expect(readiness.title, 'Perlu izin notifikasi');
      expect(readiness.needsPermissionAction, isTrue);
      expect(readiness.canSendTestNotification, isFalse);
    },
  );

  test(
    'reports less precise schedule when exact alarms are unavailable',
    () async {
      final readiness = NotificationReadiness.inexactScheduling();

      expect(readiness.status, NotificationReadinessStatus.inexactScheduling);
      expect(readiness.title, 'Jadwal mungkin tidak tepat');
      expect(readiness.needsPermissionAction, isTrue);
      expect(readiness.canSendTestNotification, isTrue);
    },
  );

  test(
    'getReadinessStatus returns inexact scheduling when exact alarm is denied',
    () async {
      await service.init();

      final readiness = await service.getReadinessStatus();

      expect(readiness.status, NotificationReadinessStatus.inexactScheduling);
      expect(readiness.title, 'Jadwal mungkin tidak tepat');
    },
  );

  test('showTestNotification sends an immediate notification', () async {
    await service.init();

    await service.showTestNotification();

    final showCall = capturedMethods.lastWhere((call) => call.method == 'show');
    expect(showCall.arguments['id'], isNot(9001));
    expect(showCall.arguments['id'], isA<int>());
    expect(showCall.arguments['title'], 'Tes notifikasi Solatify');
    expect(
      showCall.arguments['platformSpecifics']['channelId'],
      'solatify_diagnostic_channel_v2',
    );
  });

  test('what Android shows follows the language of the app', () async {
    await service.init();
    addTearDown(() => service.useLanguage(isEnglish: false));

    Map<String, String> renamed() => {
      for (final call in capturedMethods)
        if (call.method == 'createNotificationChannel')
          call.arguments['id'] as String: call.arguments['name'] as String,
    };

    capturedMethods.clear();
    await service.useLanguage(isEnglish: true);
    expect(
      renamed()['prayer_times_adhan_channel'],
      'Prayer times with the adhan',
    );
    expect(renamed(), hasLength(4));

    await service.showTestNotification();
    final shown = capturedMethods.lastWhere((call) => call.method == 'show');
    expect(shown.arguments['title'], 'Solatify test notification');

    capturedMethods.clear();
    await service.useLanguage(isEnglish: true);
    expect(renamed(), isEmpty);

    await service.useLanguage(isEnglish: false);
    expect(renamed()['prayer_times_adhan_channel'], 'Waktu salat dengan adzan');
  });

  test('getPendingNotificationIds reports platform pending IDs', () async {
    final ids = await service.getPendingNotificationIds();

    expect(ids, [1, 2]);
    expect(capturedMethods.last.method, 'pendingNotificationRequests');
  });
}
