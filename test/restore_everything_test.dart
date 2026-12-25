import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/backup/backup_service.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/theme/arabic_text_size.dart';
import 'package:solatify/core/utils/location_service.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_months.dart';
import 'package:solatify/features/dhikr/presentation/providers/dhikr_tally_provider.dart';
import 'package:solatify/features/notifications/presentation/providers/notification_scheduler_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/other_city_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/place_names_provider.dart';
import 'package:solatify/features/quran/domain/khatam_plan.dart';
import 'package:solatify/features/quran/presentation/khatam_provider.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/settings/domain/entities/extra_reminder.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';
import 'package:solatify/features/settings/presentation/widgets/backup_section.dart';
import 'package:solatify/features/tracker/domain/entities/fasting_log.dart';
import 'package:solatify/features/tracker/presentation/providers/excused_days_provider.dart';
import 'package:solatify/features/tracker/presentation/providers/fasting_provider.dart';
import 'package:solatify/features/tracker/presentation/providers/owed_prayers_provider.dart';
import 'package:solatify/features/tracker/presentation/providers/tracker_provider.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

const _plugin = MethodChannel('dexterous.com/flutter/local_notifications');
const _alarms = MethodChannel('solatify/android_prayer_alarms');

/// What a user has after some months goes to a file and from there to another
/// phone, where the app is open and has already read what that phone had.
void main() {
  tzdata.initializeTimeZones();
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  late Directory tempDir;

  setUp(() async {
    await initializeDateFormatting();
    tempDir = await Directory.systemTemp.createTemp('restore_everything_');
    Hive.init(tempDir.path);
    for (final name in BackupService.boxNames) {
      await Hive.openBox<dynamic>(name);
    }
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 100));

  /// The boxes as they are, whatever the types of their maps and lists.
  Map<String, Object?> stored() => {
    for (final name in BackupService.boxNames)
      name: jsonDecode(
        jsonEncode({
          for (final entry in Hive.box<dynamic>(name).toMap().entries)
            '${entry.key}': entry.value,
        }),
      ),
  };

  Map<String, Object?> shown(ProviderContainer app) {
    final settings = app.read(settingsProvider);
    final place = app.read(locationProvider);
    final bookmarks = app.read(quranBookmarksProvider);
    final reader = app.read(quranReaderPreferencesProvider);
    final log = app.read(trackerProvider).value;
    final plan = app.read(khatamPlanProvider);
    final tally = app.read(dhikrTallyProvider);
    final stats = app.read(trackerWeeklyStatsProvider).valueOrNull;
    return {
      'theme': settings.themeMode,
      'language': settings.language,
      'method': settings.calculationMethod,
      'madhab': settings.asrMadhab,
      'high latitude': settings.highLatitudeRule,
      'hijri calendar': settings.hijriMonths,
      'hijri': settings.hijriDayAdjustment,
      'ramadans': settings.ramadanLengths,
      'offsets': settings.prayerOffsets,
      'ihtiyat': settings.ihtiyatNoticeDismissed,
      'suggestion': settings.methodSuggestionDismissed,
      'onboarded': settings.onboardingCompleted,
      'adhan': settings.adhanNotificationsEnabled,
      'prayers with adhan': settings.enabledPrayerNotifications,
      'before': settings.preNotificationMinutes,
      'suhoor': settings.suhoorReminderMinutes,
      'suhoor rings': settings.suhoorRings,
      'extra': settings.extraReminders,
      'khatam reminder': settings.khatamReminderMinutes,
      'last third': settings.lastThirdReminderMinutes,
      'prayer ends': settings.prayerEndsReminderMinutes,
      'chosen': (
        settings.asrMadhabChosen,
        settings.highLatitudeRuleChosen,
        settings.hijriMonthsChosen,
      ),
      'sound': settings.notificationSoundMode,
      'arabic': app.read(arabicTextSizeProvider),
      'place': (place.city, place.country, place.latitude, place.timezoneName),
      'other city': app.read(otherCityProvider)?.label,
      'bookmarks': bookmarks.bookmarkedKeys,
      'last read': (bookmarks.lastReadSurah, bookmarks.lastReadVerse),
      'reader': reader.toJson(),
      'khatam': plan?.toMap(),
      'tally': (tally.count, tally.goal),
      'habits': app.read(customHabitProvider),
      'targets': {
        for (final entry in app.read(customHabitTargetProvider).entries)
          entry.key: entry.value.toJson(),
      },
      'owed prayers': app.read(owedPrayersProvider).toJson(),
      'fasting': app.read(fastingProvider).toJson(),
      'excused': app.read(excusedDaysProvider).toJson(),
      'day': app.read(trackerSelectedDateProvider),
      'log': [log?.date, log?.prayers, log?.habits, log?.habitProgress],
      'on Home': app.read(todayLogProvider).valueOrNull?.prayers,
      'first day': app.read(trackerFirstDateProvider).valueOrNull,
      'statistics': [
        stats?.totalDone,
        stats?.completionRates,
        stats?.currentStreakDays,
        stats?.smartInsightMessage,
      ],
    };
  }

  Future<void> useForMonths(ProviderContainer app) async {
    final today = DateTime.now();
    final settings = app.read(settingsProvider.notifier);
    await settings.completeOnboarding();
    await settings.updateTheme(ThemeMode.dark);
    await settings.updateLanguage('en');
    await settings.updateCalculationMethod('Turkey');
    await settings.updateAsrMadhab('hanafi');
    await settings.updateHighLatitudeRule('seventh');
    await settings.updateHijriMonths(HijriMonths.indonesia);
    await settings.updateHijriDayAdjustment(-1);
    await settings.setRamadanLength(1448, 30);
    await settings.updatePrayerOffsets('subuh', 3);
    await settings.dismissIhtiyatNotice();
    await settings.updateAdhanNotificationsEnabled(true);
    await settings.updateEnabledPrayerNotification('dzuhur', false);
    await settings.updatePreNotificationMinutes(10);
    await settings.updateSuhoorReminderMinutes(60);
    await settings.updateSuhoorRings(true);
    await settings.setExtraReminder(ExtraReminder.kahf, true);
    await settings.setExtraReminder(ExtraReminder.khatam, true);
    await settings.updateKhatamReminderMinutes(20 * 60);
    await settings.updateLastThirdReminderMinutes(45);
    await settings.updatePrayerEndsReminderMinutes(15);
    await settings.updateNotificationSoundMode('beep');
    await app.read(arabicTextSizeProvider.notifier).set(32);
    await app
        .read(locationProvider.notifier)
        .setManualCity(
          const OfflineCity(
            name: 'Istanbul',
            country: 'Türkiye',
            latitude: 41,
            longitude: 28.9784,
          ),
        );
    await app
        .read(otherCityProvider.notifier)
        .choose(
          const OfflineCity(
            name: 'Medan',
            country: 'Sumatera Utara, Indonesia',
            latitude: 3.5952,
            longitude: 98.6722,
          ),
        );

    final bookmarks = app.read(quranBookmarksProvider.notifier);
    await bookmarks.toggleBookmark(18, 10);
    await bookmarks.toggleBookmark(2, 255);
    await bookmarks.setLastRead(36, 12, 'Ya-Sin');
    await app
        .read(quranReaderPreferencesProvider.notifier)
        .updateArabicFontSize(38);
    await app
        .read(khatamPlanProvider.notifier)
        .set(
          KhatamPlan(
            lastDay: DateTime(today.year, today.month, today.day + 20),
            finished: {1: DateTime(today.year, today.month, today.day - 1)},
          ),
        );

    app.read(dhikrTallyProvider.notifier)
      ..setGoal(33)
      ..setCount(12);
    app.read(customHabitProvider.notifier).addHabit('Baca Al-Kahfi');
    app
        .read(customHabitTargetProvider.notifier)
        .setTarget('Baca Al-Kahfi', target: 2, unit: 'halaman');
    final owed = app.read(owedPrayersProvider);
    await app
        .read(owedPrayersProvider.notifier)
        .set(owed.withCount('subuh', 7));
    await app
        .read(fastingProvider.notifier)
        .setDay(DateTime(2026, 2, 20), const FastDay(fasted: true));
    final excused = app.read(excusedDaysProvider.notifier);
    await excused.setEnabled(true);
    await excused.start(
      DateTime(today.year, today.month, today.day - 2),
      ongoing: false,
    );
    final tracker = app.read(trackerProvider.notifier);
    await tracker.loadTodayLog();
    await tracker.togglePrayer('subuh');
    await tracker.toggleHabit('Baca Al-Kahfi');
    // As the page does after a tick.
    app.invalidate(trackerWeeklyStatsProvider);
    await settle();
  }

  /// The pages that are open, for what is only kept while it is looked at.
  void open(ProviderContainer app) {
    app
      ..listen(todayLogProvider, (_, _) {})
      ..listen(trackerWeeklyStatsProvider, (_, _) {})
      ..listen(trackerFirstDateProvider, (_, _) {})
      ..listen(placeNamesProvider, (_, _) {});
  }

  test('everything comes back, stored and on the screen', () async {
    final oldPhone = ProviderContainer();
    open(oldPhone);
    await useForMonths(oldPhone);
    final settingsBox = Hive.box<dynamic>(HiveService.settingsBoxName);
    await settingsBox.put('notification_history', {'lastScheduledCount': 9});
    await settingsBox.put('location_permission_asked', true);
    final inBoxes = stored();
    final onScreen = shown(oldPhone);
    final file = await const BackupService().export();
    oldPhone.dispose();
    for (final name in BackupService.boxNames) {
      await Hive.box<dynamic>(name).clear();
    }

    await settingsBox.put('notification_history', {'lastScheduledCount': 4});
    final newPhone = ProviderContainer();
    addTearDown(newPhone.dispose);
    open(newPhone);
    await newPhone.read(settingsProvider.notifier).completeOnboarding();
    await newPhone.read(quranBookmarksProvider.notifier).toggleBookmark(114, 1);
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    newPhone.read(trackerSelectedDateProvider.notifier).show(yesterday);
    await newPhone.read(trackerProvider.notifier).loadLogForDate(yesterday);
    shown(newPhone);
    await settle();

    await const BackupService().restore(file);
    refreshRestoredData(newPhone.invalidate);
    shown(newPhone);
    await settle();

    expect(shown(newPhone), onScreen);
    final after = stored();
    (after['settings']! as Map).remove(BackupService.lastBackupKey);
    // What it notes about itself is for each phone to know.
    (inBoxes['settings']! as Map)
      ..['notification_history'] = {'lastScheduledCount': 4}
      ..remove('location_permission_asked');
    expect(after, inBoxes);
  });

  test('places from an older version get the names of today', () async {
    await Hive.box<dynamic>(HiveService.settingsBoxName).put('language', 'id');
    final app = ProviderContainer();
    addTearDown(app.dispose);
    open(app);
    await settle();
    await app
        .read(locationProvider.notifier)
        .setManualCity(
          const OfflineCity(
            name: 'Surabaya',
            country: 'Jawa Timur, Indonesia',
            latitude: -7.249,
            longitude: 112.751,
          ),
        );
    Future<void> until(bool Function() isSo) async {
      for (var i = 0; i < 100 && !isSo(); i++) {
        await settle();
      }
      expect(isSo(), isTrue);
    }

    app.invalidate(placeNamesProvider);
    app.read(placeNamesProvider);
    await until(() => HiveService.getSetting('place_names') != null);

    await const BackupService().restore(
      jsonEncode({
        'app': 'solatify',
        'version': 1,
        'createdAt': '2026-12-24T00:00:00.000Z',
        'boxes': {
          'settings': {
            'language': 'id',
            'onboarding_completed': true,
            'other_city': {
              'latitude': 30.063,
              'longitude': 31.25,
              'city': 'Cairo',
              'country': 'Egypt',
              'timezone': 'Africa/Cairo',
            },
          },
          'location_cache': {
            'current': {
              'latitude': 21.427,
              'longitude': 39.826,
              'city': 'Makkah',
              'country': 'Mecca Region, Arab Saudi',
              'timezone': 'Asia/Riyadh',
            },
          },
        },
      }),
    );
    refreshRestoredData(app.invalidate);
    await until(() => HiveService.getSetting('place_names') != null);
    expect(
      app.read(locationProvider).label,
      'Makkah, Provinsi Makkah, Arab Saudi',
    );
    expect(app.read(otherCityProvider)?.label, 'Kairo, Mesir');
  });

  test('the planned adhans follow the restored sound and place', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    FlutterLocalNotificationsPlatform.instance =
        AndroidFlutterLocalNotificationsPlugin();
    final planned = <int, ({Object? sound, String text})>{};
    messenger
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
              planned[values['id']! as int] = (
                sound: values['soundMode'],
                text: '${values['title']} ${values['body']}',
              );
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
    final place = Hive.box<dynamic>(HiveService.locationBoxName);
    Future<void> use(String sound, String city) async {
      await settings.put('notification_sound_mode', sound);
      // Towns side by side: every prayer at the same minute.
      await place.put('current', {
        'latitude': -6.2,
        'longitude': 106.85,
        'city': city,
        'country': 'Indonesia',
        'timezone': 'Asia/Jakarta',
      });
    }

    await use('silent', 'Menteng');
    final file = await const BackupService().export();
    await use('adhan', 'Gambir');

    final app = ProviderContainer();
    addTearDown(app.dispose);
    app.listen(notificationSchedulerProvider, (_, _) {});
    await settle();
    expect(planned.values.map((alarm) => alarm.sound).toSet(), {'adhan'});
    expect(
      planned.values.where((alarm) => alarm.text.contains('Gambir')),
      isNotEmpty,
    );

    await const BackupService().restore(file);
    refreshRestoredData(app.invalidate);
    await settle();
    expect(planned.values.map((alarm) => alarm.sound).toSet(), {'silent'});
    expect(
      planned.values.where((alarm) => alarm.text.contains('Menteng')),
      isNotEmpty,
    );
    expect(
      planned.values.where((alarm) => alarm.text.contains('Gambir')),
      isEmpty,
    );
  });
}
