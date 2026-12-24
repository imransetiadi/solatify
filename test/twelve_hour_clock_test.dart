import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/utils/clock_time.dart';
import 'package:solatify/features/notifications/presentation/providers/notification_scheduler_provider.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/location_entity.dart';
import 'package:solatify/features/prayer_schedule/domain/services/schedule_month.dart';
import 'package:solatify/features/prayer_schedule/presentation/month_schedule_table.dart';
import 'package:solatify/features/prayer_schedule/presentation/screens/prayer_schedule_screen.dart';
import 'package:solatify/features/prayer_widget/presentation/prayer_widget_provider.dart';
import 'package:solatify/features/settings/domain/entities/settings_state.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

const _plugin = MethodChannel('dexterous.com/flutter/local_notifications');
const _alarms = MethodChannel('solatify/android_prayer_alarms');

/// Leaves the app, sets the phone to 24 hours or not, and comes back.
void _setPhone(TestWidgetsFlutterBinding binding, {required bool uses24Hours}) {
  const away = [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ];
  away.forEach(binding.handleAppLifecycleStateChanged);
  binding.platformDispatcher.alwaysUse24HourFormatTestValue = uses24Hours;
  [
    ...away.reversed.skip(1),
    AppLifecycleState.resumed,
  ].forEach(binding.handleAppLifecycleStateChanged);
}

/// Many countries write 6:28 PM, not 18:28. The phone knows which.
void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  late Directory folder;

  setUp(() async {
    tzdata.initializeTimeZones();
    await initializeDateFormatting();
    folder = Directory.systemTemp.createTempSync('twelve_hours');
    Hive.init(folder.path);
    await Hive.openBox<dynamic>(HiveService.settingsBoxName);
    await Hive.openBox<dynamic>(HiveService.locationBoxName);
  });

  tearDown(() async {
    await Hive.close();
    folder.deleteSync(recursive: true);
  });

  test('a time of day in both ways', () {
    String both(int hour, int minute) {
      final time = DateTime(2027, 3, 27, hour, minute);
      return [
        formatClockTime(time, uses24Hours: true),
        formatClockTime(time, uses24Hours: false),
        formatShortClockTime(time, uses24Hours: true),
        formatShortClockTime(time, uses24Hours: false),
      ].join('|').replaceAll('\u00A0', '_');
    }

    expect(both(0, 5), '00:05|12:05_AM|00:05|12:05');
    expect(both(4, 49), '04:49|4:49_AM|04:49|4:49');
    expect(both(12, 9), '12:09|12:09_PM|12:09|12:09');
    expect(both(18, 28), '18:28|6:28_PM|18:28|6:28');
  });

  test('the month table has no room for PM, but says it', () {
    final table = buildMonthScheduleTable(
      month: ScheduleMonth.of(DateTime(2027, 3, 27), MonthCalendar.gregorian),
      location: const LocationEntity(
        city: 'London',
        country: 'United Kingdom',
        latitude: 51.5074,
        longitude: -0.1278,
        timezoneName: 'Europe/London',
      ),
      settings: const SettingsState(
        themeMode: ThemeMode.light,
        language: 'en',
        calculationMethod: 'MWL',
        onboardingCompleted: true,
        prayerOffsets: {},
        adhanNotificationsEnabled: true,
      ),
      l: AppLocalizations(const Locale('en')),
      uses24Hours: false,
    );
    final row = table.rows[26];
    expect(row.cells[6], matches(RegExp(r'^6:2\d$')));
    expect(row.label, contains('Maghrib ${row.cells[6]}\u00A0PM'));
    expect(row.label, contains('Fajr ${row.cells[2]}\u00A0AM'));
  });

  test('the home screen widget gets the times as the phone writes them', () {
    final slots = buildPrayerWidgetSlots(
      todayTimes: {'magrib': DateTime(2027, 3, 27, 18, 28)},
      tomorrowTimes: {'subuh': DateTime(2027, 3, 28, 4, 49)},
      uses24Hours: false,
    );
    expect(slots.map((slot) => slot.timeLabel), [
      '6:28\u00A0PM',
      '4:49\u00A0AM',
    ]);
  });

  testWidgets('the schedule follows the phone', (tester) async {
    tester.view.physicalSize = const Size(360, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        child: Consumer(
          builder: (context, ref, _) => MaterialApp(
            locale: const Locale('id'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            // As in main.dart.
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(alwaysUse24HourFormat: ref.watch(uses24HoursProvider)),
              child: child!,
            ),
            home: PrayerScheduleScreen(initialDate: DateTime(2027, 3, 27)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final in24Hours = find.textContaining(RegExp(r'^(1[3-9]|2\d):\d\d$'));
    final in12Hours = find.textContaining(RegExp('^\\d+:\\d\\d\u00A0[AP]M\$'));
    expect(in24Hours, findsNWidgets(3));
    expect(in12Hours, findsNothing);

    _setPhone(tester.binding, uses24Hours: false);
    await tester.pumpAndSettle();
    expect(in24Hours, findsNothing);
    // Five prayers, sunrise and the last third of the night.
    expect(in12Hours, findsNWidgets(7));
  });

  test('planned notifications are written anew', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    FlutterLocalNotificationsPlatform.instance =
        AndroidFlutterLocalNotificationsPlugin();
    final planned = <int, String>{};
    final messenger = binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(_plugin, (call) async {
        return call.method == 'pendingNotificationRequests' ? <Object>[] : true;
      })
      ..setMockMethodCallHandler(_alarms, (call) async {
        switch (call.method) {
          case 'getPendingPrayerAlarmIds':
            return planned.keys.toList();
          case 'syncPrayerAlarms':
            final arguments = call.arguments as Map<Object?, Object?>;
            (arguments['cancelIds']! as List<Object?>).forEach(planned.remove);
            for (final alarm in arguments['alarms']! as List<Object?>) {
              final values = alarm! as Map<Object?, Object?>;
              if (values['isReminder'] == true) continue;
              planned[values['id']! as int] = values['body']! as String;
            }
            return <int>[];
        }
        return true;
      });
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      messenger
        ..setMockMethodCallHandler(_plugin, null)
        ..setMockMethodCallHandler(_alarms, null);
    });
    final settings = Hive.box<dynamic>(HiveService.settingsBoxName);
    await settings.put('onboarding_completed', true);
    await settings.put('adhan_notifications_enabled', true);

    final app = ProviderContainer();
    addTearDown(app.dispose);
    app.listen(notificationSchedulerProvider, (_, _) {});
    Future<void> settle() =>
        Future<void>.delayed(const Duration(milliseconds: 100));
    await settle();
    expect(planned, isNotEmpty);
    expect(planned.values.where((text) => text.contains('PM')), isEmpty);

    _setPhone(binding, uses24Hours: false);
    await settle();
    expect(planned.values, everyElement(matches(RegExp('\u00A0[AP]M'))));
  });
}
