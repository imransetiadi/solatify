import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_local_notifications_platform_interface/flutter_local_notifications_platform_interface.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/features/notifications/data/services/notification_service.dart';
import 'package:solatify/features/settings/presentation/screens/adhan_recordings_screen.dart';

/// Only the adhan for Fajr says "as-salatu khayrun minan-nawm", so Fajr has a
/// recording of its own and no other prayer may use it.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const kotlin = 'android/app/src/main/kotlin/com/solatify/app/solatify';
  final androidFajr = File('android/app/src/main/res/raw/adhan_fajr.mp3');
  final androidOthers = File('android/app/src/main/res/raw/adhan.mp3');

  test('Android plays the recording of Fajr for Fajr only', () {
    final service = File(
      '$kotlin/service/AdhanPlaybackService.kt',
    ).readAsStringSync();
    final receiver = File(
      '$kotlin/notifications/PrayerAlarmReceiver.kt',
    ).readAsStringSync();

    expect(service, contains('FAJR_KEY = "subuh"'));
    expect(
      service,
      contains(
        'if (prayerKey == FAJR_KEY) R.raw.adhan_fajr else R.raw.adhan\n',
      ),
    );
    expect('R.raw.adhan_fajr'.allMatches(service), hasLength(1));
    expect(
      receiver,
      contains('.putExtra(AdhanPlaybackService.EXTRA_PRAYER_KEY, prayerKey)'),
    );
  });

  test('Isha of the same minute does not replace the adhan for Fajr', () {
    // Far north both begin together; a new adhan otherwise stops the one that
    // is playing.
    final service = File(
      '$kotlin/service/AdhanPlaybackService.kt',
    ).readAsStringSync();
    final check = service.indexOf(
      'mediaPlayer != null && prayerKey == FAJR_KEY && nextPrayer != FAJR_KEY',
    );
    expect(check, greaterThan(0));
    // Android stops the app when a service that it started for the foreground
    // does not call startForeground, also when it has nothing to do.
    expect(service.indexOf('startForeground(PLAYBACK'), lessThan(check));
    expect(service.indexOf('prayerKey = nextPrayer'), greaterThan(check));

    expect(
      File('ios/Runner/AppDelegate.swift').readAsStringSync(),
      contains(
        'if isPlaying, self.prayerKey == Self.fajrKey, '
        'prayerKey != Self.fajrKey',
      ),
    );
  });

  test('the iPhone app carries both recordings of Fajr', () {
    final project = File(
      'ios/Runner.xcodeproj/project.pbxproj',
    ).readAsStringSync();
    for (final name in ['adhan_fajr.mp3', 'adhan_fajr_short.caf']) {
      // Declared, in the group, and copied into the app.
      expect('$name in Resources */,'.allMatches(project), hasLength(1));
      expect('$name in Resources */ = {'.allMatches(project), hasLength(1));
      expect('/* $name */,'.allMatches(project), hasLength(1));
      expect('/* $name */ = {'.allMatches(project), hasLength(1));
    }
    expect(
      File('ios/Runner/adhan_fajr.mp3').readAsBytesSync(),
      androidFajr.readAsBytesSync(),
    );
    expect(
      androidFajr.readAsBytesSync(),
      isNot(androidOthers.readAsBytesSync()),
    );
    // 8-bit 22.05 kHz mono: under 30 seconds, or iOS plays its own sound.
    expect(
      File('ios/Runner/adhan_fajr_short.caf').lengthSync(),
      inInclusiveRange(20 * 22050, 30 * 22050 - 1),
    );
    expect(
      File('ios/Runner/AppDelegate.swift').readAsStringSync(),
      contains('prayerKey == Self.fajrKey ? "adhan_fajr" : "adhan"'),
    );
  });

  group('the iPhone notification', () {
    const channel = MethodChannel('dexterous.com/flutter/local_notifications');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final scheduled = <Map<Object?, Object?>>[];

    setUp(() {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      FlutterLocalNotificationsPlatform.instance =
          IOSFlutterLocalNotificationsPlugin();
      scheduled.clear();
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'zonedSchedule') {
          scheduled.add(call.arguments as Map<Object?, Object?>);
          return null;
        }
        return call.method == 'initialize' ? true : null;
      });
    });

    tearDown(() {
      debugDefaultTargetPlatformOverride = null;
      messenger.setMockMethodCallHandler(channel, null);
    });

    Future<String?> soundOf(
      String prayerKey, {
      bool isReminder = false,
      String soundMode = 'adhan',
    }) async {
      scheduled.clear();
      await NotificationService().schedulePrayerNotification(
        prayerKey: prayerKey,
        location: 'Bekasi',
        prayerTime: '04:20',
        notificationTime: DateTime.now().add(const Duration(days: 1)),
        timezoneName: 'Asia/Jakarta',
        notificationId: 1001,
        isReminder: isReminder,
        soundMode: soundMode,
        reminderMinutes: isReminder ? 10 : null,
        requestIosPermission: false,
      );
      final details = scheduled.single['platformSpecifics'] as Map;
      return details['sound'] as String?;
    }

    test('opens with the voice of Fajr, and only then', () async {
      expect(await soundOf('subuh'), 'adhan_fajr_short.caf');
      for (final other in ['dzuhur', 'ashar', 'magrib', 'isya']) {
        expect(await soundOf(other), 'adhan_short.caf', reason: other);
      }
    });

    test('before Fajr or without the adhan it is never the adhan', () async {
      expect(await soundOf('subuh', isReminder: true), isNull);
      expect(await soundOf('subuh', soundMode: 'beep'), isNull);
      expect(await soundOf('subuh', soundMode: 'silent'), isNull);
    });
  });

  test('the register describes the files that are in the app', () {
    final register = File('docs/adhan-recordings.md').readAsStringSync();
    for (final file in [androidFajr, androidOthers]) {
      expect(
        register,
        contains('| Size in the app | ${file.lengthSync()} bytes |'),
        reason: file.path,
      );
    }
    expect(
      File('ios/Runner/adhan.mp3').readAsBytesSync(),
      androidOthers.readAsBytesSync(),
    );
    // Under 30 seconds, or iOS plays its own sound.
    expect(
      File('ios/Runner/adhan_short.caf').lengthSync(),
      inInclusiveRange(20 * 22050, 30 * 22050 - 1),
    );
  });

  for (final language in ['id', 'en']) {
    testWidgets('the page gives the credit the licence asks for: $language', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(language),
          supportedLocales: const [Locale('id'), Locale('en')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const AdhanRecordingsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      final register = File('docs/adhan-recordings.md').readAsStringSync();
      for (final part in [
        'Ahmed Khalaf',
        'github.com/nandxorandor/Athan',
        'CC BY 4.0',
        'creativecommons.org/licenses/by/4.0',
      ]) {
        expect(find.textContaining(part), findsOneWidget, reason: part);
        expect(register, contains(part));
      }
      expect(
        find.textContaining(language == 'id' ? 'Yang diubah' : 'Changes'),
        findsOneWidget,
      );
    });
  }
}
