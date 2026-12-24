import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/today_provider.dart';
import 'package:solatify/features/notifications/presentation/providers/notification_scheduler_provider.dart';
import 'package:solatify/features/settings/data/datasources/settings_local_data_source.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';
import 'package:solatify/features/settings/presentation/screens/settings_screen.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

const _plugin = MethodChannel('dexterous.com/flutter/local_notifications');
const _alarms = MethodChannel('solatify/android_prayer_alarms');

/// The suhoor reminder can ring like an alarm clock on Android: a sound of a
/// second wakes nobody.
void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = binding.defaultBinaryMessenger;

  setUp(() async {
    tzdata.initializeTimeZones();
    for (final box in [
      HiveService.settingsBoxName,
      HiveService.locationBoxName,
    ]) {
      await Hive.openBox<dynamic>(box, bytes: Uint8List(0));
    }
    await Hive.box<dynamic>(HiveService.settingsBoxName).putAll({
      'onboarding_completed': true,
      'adhan_notifications_enabled': true,
      'suhoor_reminder_minutes': 45,
    });
    messenger.setMockMethodCallHandler(_plugin, (_) async => null);
  });

  tearDown(() async {
    messenger
      ..setMockMethodCallHandler(_plugin, null)
      ..setMockMethodCallHandler(_alarms, null);
    await Hive.close();
  });

  group('the plan', () {
    /// Plans in Ramadan 1448 and gives the sound of each kind of alarm.
    Future<Map<String, Set<String>>> sounds(
      TargetPlatform platform, {
      required bool rings,
      String general = 'adhan',
      bool changedLater = false,
    }) async {
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      FlutterLocalNotificationsPlatform.instance =
          AndroidFlutterLocalNotificationsPlugin();
      final planned = <int, (String, String)>{};
      var changes = 0;
      messenger
        ..setMockMethodCallHandler(_plugin, (call) async {
          return call.method == 'pendingNotificationRequests'
              ? <Object>[]
              : true;
        })
        ..setMockMethodCallHandler(_alarms, (call) async {
          if (call.method == 'getPendingPrayerAlarmIds') {
            return planned.keys.toList();
          }
          if (call.method != 'syncPrayerAlarms') return true;
          final arguments = call.arguments as Map<Object?, Object?>;
          (arguments['cancelIds']! as List<Object?>).forEach(planned.remove);
          final alarms = arguments['alarms']! as List<Object?>;
          changes = alarms.length;
          for (final alarm in alarms.cast<Map<Object?, Object?>>()) {
            planned[alarm['id']! as int] = (
              alarm['prayerKey']! as String,
              alarm['soundMode']! as String,
            );
          }
          return <int>[];
        });
      final box = Hive.box<dynamic>(HiveService.settingsBoxName);
      await box.put('notification_sound_mode', general);
      if (!changedLater) await box.put('suhoor_rings', rings);

      final app = ProviderContainer(
        overrides: [
          clockProvider.overrideWithValue(() => DateTime.utc(2027, 2, 20, 3)),
        ],
      );
      addTearDown(app.dispose);
      app.listen(notificationSchedulerProvider, (_, _) {});
      Future<void> settle() =>
          Future<void>.delayed(const Duration(milliseconds: 200));
      await settle();
      if (changedLater) {
        final all = changes;
        await app.read(settingsProvider.notifier).updateSuhoorRings(rings);
        await settle();
        expect(changes, inExclusiveRange(0, all ~/ 4));
      }
      return {
        for (final (key, _) in planned.values)
          key: {
            for (final (other, sound) in planned.values)
              if (other == key) sound,
          },
      };
    }

    test('only suhoor rings, whatever the sound of the others', () async {
      for (final general in ['adhan', 'beep', 'silent']) {
        final plan = await sounds(
          TargetPlatform.android,
          rings: true,
          general: general,
        );
        expect(plan['sahur'], {'ring'});
        expect(plan['subuh'], {general});
        expect(plan['isya'], {general});
      }
    });

    test('it does not ring unless chosen', () async {
      final plan = await sounds(TargetPlatform.android, rings: false);
      expect(plan['sahur'], {'adhan'});
    });

    test('a change plans the nights again, and nothing else', () async {
      final plan = await sounds(
        TargetPlatform.android,
        rings: true,
        changedLater: true,
      );
      expect(plan['sahur'], {'ring'});
      expect(plan['subuh'], {'adhan'});
    });
  });

  group('in Settings', () {
    Future<void> open(
      WidgetTester tester, {
      String language = 'id',
      double textScale = 1,
    }) async {
      tester.view.physicalSize = const Size(360, 6000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            locale: Locale(language),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            builder: (context, child) => MediaQuery.withClampedTextScaling(
              minScaleFactor: textScale,
              maxScaleFactor: textScale,
              child: child!,
            ),
            home: const SettingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> tap(WidgetTester tester, String label) async {
      await tester.tap(find.text(label));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
    }

    testWidgets('the switch is there while the reminder is on, and saved', (
      tester,
    ) async {
      await open(tester);
      expect(find.text('Coba bunyinya'), findsNothing);
      await tap(tester, 'Berdering seperti alarm');
      expect(find.text('Coba bunyinya'), findsOneWidget);
      expect(
        const SettingsLocalDataSourceImpl().getSettings().suhoorRings,
        isTrue,
      );
    });

    testWidgets('not without the reminder, and not on iPhone', (tester) async {
      final box = Hive.box<dynamic>(HiveService.settingsBoxName);
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await open(tester);
      expect(find.text('Berdering seperti alarm'), findsNothing);
      debugDefaultTargetPlatformOverride = null;

      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() => box.put('suhoor_reminder_minutes', 0));
      await open(tester);
      expect(find.text('Berdering seperti alarm'), findsNothing);
    });

    testWidgets('it can be heard now, and stopped', (tester) async {
      final calls = <MethodCall>[];
      var ended = Completer<void>();
      messenger.setMockMethodCallHandler(_alarms, (call) async {
        if (call.method.toLowerCase().contains('ring')) calls.add(call);
        if (call.method == 'ringNow') await ended.future;
        if (call.method == 'stopRinging') ended.complete();
        return null;
      });
      await tester.runAsync(
        () => Hive.box<dynamic>(
          HiveService.settingsBoxName,
        ).put('suhoor_rings', true),
      );
      await open(tester, language: 'en');

      await tap(tester, 'Try the sound');
      final alarm = calls.single.arguments as Map<Object?, Object?>;
      expect(calls.single.method, 'ringNow');
      expect(alarm['soundMode'], 'ring');
      expect(alarm['prayerKey'], 'sahur');
      expect(alarm['title'], 'Trying the suhoor reminder');
      expect(alarm['scheduledAtMillis'], isA<int>());
      expect(find.text('Try the sound'), findsNothing);

      await tap(tester, 'Stop');
      expect(calls.last.method, 'stopRinging');
      expect(find.text('Try the sound'), findsOneWidget);

      // It ends by itself.
      ended = Completer<void>();
      await tap(tester, 'Try the sound');
      expect(find.text('Stop'), findsOneWidget);
      ended.complete();
      await tester.pumpAndSettle();
      expect(find.text('Try the sound'), findsOneWidget);
    });

    testWidgets('it stops when the page is left', (tester) async {
      final calls = <String>[];
      messenger.setMockMethodCallHandler(_alarms, (call) async {
        if (call.method.toLowerCase().contains('ring')) calls.add(call.method);
        if (call.method == 'ringNow') await Completer<void>().future;
        return null;
      });
      await tester.runAsync(
        () => Hive.box<dynamic>(
          HiveService.settingsBoxName,
        ).put('suhoor_rings', true),
      );
      await open(tester);
      await tap(tester, 'Coba bunyinya');
      await tester.pumpWidget(const SizedBox());
      expect(calls, ['ringNow', 'stopRinging']);
    });

    for (final language in ['id', 'en']) {
      testWidgets('it fits with the largest text ($language)', (tester) async {
        await tester.runAsync(
          () => Hive.box<dynamic>(
            HiveService.settingsBoxName,
          ).put('suhoor_rings', true),
        );
        await open(tester, language: language, textScale: 2);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('on Android', () {
    String kotlin(String path) => File(
      'android/app/src/main/kotlin/com/solatify/app/solatify/$path.kt',
    ).readAsStringSync();
    final service = kotlin('service/AdhanPlaybackService');
    final receiver = kotlin('notifications/PrayerAlarmReceiver');

    test('the alarm sound of the phone, for a minute, never the adhan', () {
      expect(service, contains('if (rings) ringPlayer() else adhanPlayer()'));
      final ring = service.substring(
        service.indexOf('fun ringPlayer()'),
        service.indexOf('fun preparedPlayer('),
      );
      expect(ring, contains('DEFAULT_ALARM_ALERT_URI'));
      expect(ring, contains('isLooping = true'));
      expect(ring, isNot(contains('R.raw')));
      expect(service, contains('RING_LENGTH = 60_000L'));
      expect(service, contains('postDelayed(::stopSelf, RING_LENGTH)'));
      // Without the service its category sounds: the one with the short sound.
      expect(
        receiver,
        contains(
          'SOUND_MODE_BEEP, AdhanPlaybackService.SOUND_MODE_RING -> '
          'BEEP_CHANNEL_ID',
        ),
      );
    });

    test('it stops vibrating with the sound, and for another sound', () {
      for (final function in ['releasePlayer', 'pauseForOtherSound']) {
        final start = service.indexOf('fun $function()');
        expect(
          service.substring(start, service.indexOf('\n    }\n', start)),
          contains('stopVibrating()'),
          reason: function,
        );
      }
    });

    test('opening its notification stops it', () {
      final activity = kotlin('MainActivity');
      expect('stopRingingFor(intent)'.allMatches(activity), hasLength(2));
      expect(service, contains('if (playingPrayer != SUHOOR_KEY) return'));
    });
  });
}
