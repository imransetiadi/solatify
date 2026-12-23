import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart' show DateUtils, Locale;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/navigation/app_routes.dart';
import 'package:solatify/features/notifications/data/services/notification_service.dart';
import 'package:solatify/features/notifications/domain/services/prayer_notification_planner.dart';
import 'package:solatify/features/tracker/domain/entities/prayer_log_entity.dart';
import 'package:solatify/features/tracker/domain/repositories/tracker_repository.dart';
import 'package:solatify/features/tracker/presentation/providers/excused_days_provider.dart';
import 'package:solatify/features/tracker/presentation/providers/prayed_ticks_provider.dart';
import 'package:solatify/features/tracker/presentation/providers/tracker_provider.dart';

const _channel = MethodChannel('solatify/android_prayer_alarms');
const _kotlin = 'android/app/src/main/kotlin/com/solatify/app/solatify';

/// The Android side, as in PrayedStore.
class _Phone {
  final waiting = <Map<String, String>>[];
  String? hiddenThrough;

  void tick(String prayerKey, String logDate) =>
      waiting.add({'prayerKey': prayerKey, 'logDate': logDate});

  Future<Object?> answer(MethodCall call) async {
    final arguments = (call.arguments as Map?) ?? const {};
    switch (call.method) {
      case 'waitingPrayed':
        return [...waiting];
      case 'forgetPrayed':
        waiting.removeRange(0, arguments['count'] as int);
      case 'hidePrayedButtonThrough':
        hiddenThrough = arguments['day'] as String?;
    }
    return null;
  }
}

/// Cannot save anything.
class _FullPhone implements TrackerRepository {
  @override
  Future<void> updatePrayerStatus(DateTime date, String prayerKey, bool _) =>
      throw const FileSystemException('No space left on device');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Directory folder;
  late _Phone phone;

  setUp(() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    folder = await Directory.systemTemp.createTemp('prayed_button');
    Hive.init(folder.path);
    phone = _Phone();
    messenger.setMockMethodCallHandler(_channel, phone.answer);
  });

  tearDown(() async {
    messenger.setMockMethodCallHandler(_channel, null);
    debugDefaultTargetPlatformOverride = null;
    await Hive.close();
    await folder.delete(recursive: true);
  });

  ProviderContainer app({List<Override> overrides = const []}) {
    final container = ProviderContainer(overrides: overrides);
    addTearDown(container.dispose);
    return container;
  }

  Future<PrayerLogEntity> logOn(ProviderContainer container, DateTime date) =>
      container.read(trackerRepositoryProvider).getLogByDate(date);

  group('the plan', () {
    DateTime at(int day, int hour, [int minute = 0]) =>
        DateTime(2027, 6, day, hour, minute);
    Map<String, DateTime?> times(int day) => {
      'subuh': at(day, 3),
      'dzuhur': at(day, 13),
      'ashar': at(day, 17),
      'magrib': at(day, 22),
      'isya': at(day + 1, 0, 30),
    };

    test('names the day of each prayer, but none for a reminder', () {
      final requests = buildPrayerNotificationRequests(
        today: times(10),
        tomorrow: times(11),
        lateTimes: {'isya': at(10, 0, 30)},
        now: at(10, 0, 5),
        preNotificationMinutes: 10,
      );

      DateTime? day(int id) => requests
          .singleWhere((request) => request.notificationId == id)
          .logDate;
      // An Isha after midnight belongs to the day before.
      expect(DateUtils.dateOnly(day(adhanNotificationId(-1, 4))!), at(9, 0));
      expect(DateUtils.dateOnly(day(adhanNotificationId(0, 0))!), at(10, 0));
      expect(DateUtils.dateOnly(day(adhanNotificationId(0, 4))!), at(10, 0));
      expect(DateUtils.dateOnly(day(adhanNotificationId(1, 1))!), at(11, 0));
      expect(
        requests.where((request) => request.isReminder),
        everyElement(
          isA<Object>().having((r) => (r as dynamic).logDate, 'day', null),
        ),
      );
    });
  });

  group('the tracker', () {
    test(
      'gets the prayers that were ticked while the app was closed',
      () async {
        phone
          ..tick('isya', '2027-06-09')
          ..tick('subuh', '2027-06-10');
        final container = app();
        await container.read(prayedTicksProvider.notifier).fetch();

        expect(
          (await logOn(
            container,
            DateTime(2027, 6, 9),
          )).getPrayerStatus('isya'),
          PrayerStatus.onTime,
        );
        final log = await logOn(container, DateTime(2027, 6, 10));
        expect(log.isPrayerDone('subuh'), isTrue);
        expect(log.isPrayerDone('dzuhur'), isFalse);
        expect(phone.waiting, isEmpty);
      },
    );

    test('keeps what the user already wrote about a prayer', () async {
      final container = app();
      final day = DateTime(2027, 6, 10);
      await container
          .read(trackerRepositoryProvider)
          .updatePrayerStatusDetail(day, 'subuh', PrayerStatus.late);
      phone.tick('subuh', '2027-06-10');
      await container.read(prayedTicksProvider.notifier).fetch();

      expect(
        (await logOn(container, day)).getPrayerStatus('subuh'),
        PrayerStatus.late,
      );
    });

    test('shows a tick at once when it is open', () async {
      final container = app()..read(prayedTicksProvider);
      final today = DateUtils.dateOnly(DateTime.now());
      await container.read(trackerProvider.notifier).loadLogForDate(today);
      expect(
        container.read(trackerProvider).value!.isPrayerDone('dzuhur'),
        isFalse,
      );

      phone.tick('dzuhur', DateUtils.dateOnly(today).toString().split(' ')[0]);
      // What MainActivity sends.
      await messenger.handlePlatformMessage(
        _channel.name,
        _channel.codec.encodeMethodCall(const MethodCall('prayed')),
        (_) {},
      );
      await container.read(prayedTicksProvider.notifier).fetch();

      expect(
        container.read(trackerProvider).value!.isPrayerDone('dzuhur'),
        isTrue,
      );
      expect(phone.waiting, isEmpty);
    });

    test('forgets each tick once when asked twice at a time', () async {
      phone.tick('subuh', '2027-06-10');
      final notifier = app().read(prayedTicksProvider.notifier);
      final both = Future.wait([notifier.fetch(), notifier.fetch()]);
      phone.tick('dzuhur', '2027-06-10');
      await both;
      await notifier.fetch();
      expect(phone.waiting, isEmpty);
    });

    test('leaves a tick on the phone when it cannot be saved', () async {
      phone.tick('subuh', '2027-06-10');
      final container = app(
        overrides: [trackerRepositoryProvider.overrideWithValue(_FullPhone())],
      );
      await container.read(prayedTicksProvider.notifier).fetch();
      expect(phone.waiting, hasLength(1));
    });
  });

  group('days without prayers', () {
    test('have no button', () async {
      final container = app()..read(prayedTicksProvider);
      final notifier = container.read(excusedDaysProvider.notifier);
      await pumpEventQueue();
      expect(phone.hiddenThrough, isNull);

      await notifier.setEnabled(true);
      final today = DateUtils.dateOnly(DateTime.now());
      await notifier.start(today, ongoing: true);
      await pumpEventQueue();
      expect(phone.hiddenThrough, '9999-12-31');

      final yesterday = DateTime(today.year, today.month, today.day - 1);
      await notifier.start(yesterday, ongoing: false);
      await notifier.finishOn(yesterday);
      await pumpEventQueue();
      expect(phone.hiddenThrough, yesterday.toString().split(' ')[0]);

      await notifier.setEnabled(false);
      await pumpEventQueue();
      expect(phone.hiddenThrough, isNull);
    });
  });

  group('the Android side', () {
    final receiver = File(
      '$_kotlin/notifications/PrayedReceiver.kt',
    ).readAsStringSync();

    test('names the prayers like the app', () {
      for (final key in prayerNotificationKeys) {
        final english = AppLocalizations(const Locale('en')).prayerName(key);
        final indonesian = AppLocalizations(const Locale('id')).prayerName(key);
        expect(
          receiver,
          contains('"$key" -> if (isEnglish) "$english" else "$indonesian"'),
        );
      }
    });

    test('opens the tracker', () {
      final scheduler = File(
        '$_kotlin/notifications/PrayerAlarmScheduler.kt',
      ).readAsStringSync();
      expect(
        scheduler,
        contains('const val TRACKER_ROUTE = "${AppRoutes.tracker}"'),
      );
      expect(scheduler, contains('SCHEDULE_ROUTE + TRACKER_ROUTE'));
    });

    test('answers what the app asks', () {
      final activity = File('$_kotlin/MainActivity.kt').readAsStringSync();
      for (final method in [
        'waitingPrayed',
        'forgetPrayed',
        'hidePrayedButtonThrough',
      ]) {
        expect(activity, contains('"$method" ->'));
      }
      expect(activity, contains('invokeMethod("prayed", null)'));
    });

    test('has the button before the phone is unlocked after a restart', () {
      final manifest = File(
        'android/app/src/main/AndroidManifest.xml',
      ).readAsStringSync();
      expect(
        manifest,
        matches(
          RegExp(
            r'android:name="\.notifications\.PrayedReceiver"\s+'
            'android:directBootAware="true"\\s+'
            'android:exported="false"',
          ),
        ),
      );
    });
  });
}
