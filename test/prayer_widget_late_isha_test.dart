import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/services/today_provider.dart';
import 'package:solatify/core/utils/timezone_database.dart';
import 'package:solatify/features/home/presentation/providers/countdown_provider.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/location_entity.dart';
import 'package:solatify/features/prayer_schedule/domain/repositories/location_repository.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/prayer_times_provider.dart';
import 'package:solatify/features/prayer_widget/presentation/prayer_widget_provider.dart';
import 'package:solatify/features/settings/domain/entities/settings_state.dart';
import 'package:solatify/features/settings/domain/repositories/settings_repository.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';
import 'package:timezone/timezone.dart' as tz;

/// The widget where Isha begins after midnight or beside the next Fajr, as in
/// the summer of Europe. It has to agree with Home.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  TimezoneDatabase.ensureInitialized();

  const names = ['Subuh', 'Dzuhur', 'Ashar', 'Magrib', 'Isya'];

  group('Isha and the next Fajr', () {
    // 40 days: long lists are sorted in another way than short ones.
    List<PrayerWidgetSlot> slots({required int fajr, required int isha}) {
      Map<String, DateTime> day(int d) => {
        'subuh': DateTime(2027, 6, d, 1, fajr),
        'dzuhur': DateTime(2027, 6, d, 13),
        'ashar': DateTime(2027, 6, d, 17),
        'magrib': DateTime(2027, 6, d, 21, 30),
        'isya': DateTime(2027, 6, d + 1, 1, isha),
      };
      return buildPrayerWidgetSlots(
        uses24Hours: true,
        todayTimes: day(1),
        tomorrowTimes: day(2),
        laterDays: [for (var d = 3; d <= 40; d++) day(d)],
      );
    }

    /// What the widget shows one after the other from noon on Monday the 14th.
    List<String> shown(List<PrayerWidgetSlot> slots) {
      final result = <String>[];
      var now = DateTime(2027, 6, 14, 12);
      while (now.isBefore(DateTime(2027, 6, 15, 14))) {
        final next = nextPrayerWidgetSlot(slots, now)!;
        // The native widget moves on a second after it.
        now = next.time.add(const Duration(seconds: 1));
        result.add('${next.name} ${next.timeLabel}');
      }
      return result;
    }

    test('at the same minute: Isha comes after Maghrib', () {
      expect(shown(slots(fajr: 5, isha: 5)), [
        'Dzuhur 13:00',
        'Ashar 17:00',
        'Magrib 21:30',
        'Isya 01:05',
        'Dzuhur 13:00',
        'Ashar 17:00',
      ]);
    });

    test('Fajr a few minutes earlier: Isha still, with its own time', () {
      final all = slots(fajr: 5, isha: 8);
      expect(shown(all).sublist(2, 5), [
        'Magrib 21:30',
        'Isya 01:08',
        'Dzuhur 13:00',
      ]);
      final next = nextPrayerWidgetSlot(all, DateTime(2027, 6, 14, 23))!;
      expect(next.time, DateTime(2027, 6, 15, 1, 8));
    });

    test('Fajr much earlier: Fajr comes after Maghrib, and Isha never', () {
      expect(shown(slots(fajr: 5, isha: 40)).sublist(2, 5), [
        'Magrib 21:30',
        'Subuh 01:05',
        'Dzuhur 13:00',
      ]);
    });

    test('Fajr later: one after the other', () {
      expect(shown(slots(fajr: 30, isha: 5)).sublist(2, 6), [
        'Magrib 21:30',
        'Isya 01:05',
        'Subuh 01:30',
        'Dzuhur 13:00',
      ]);
    });
  });

  group('in Paris', () {
    final paris = tz.getLocation('Europe/Paris');

    Future<ProviderContainer> at(DateTime now) async {
      final container = ProviderContainer(
        overrides: [
          clockProvider.overrideWithValue(() => now),
          settingsProvider.overrideWith((_) => SettingsNotifier(_Settings())),
          locationRepositoryProvider.overrideWithValue(_Paris()),
        ],
      );
      addTearDown(container.dispose);
      container.read(prayerTimesProvider);
      await container.read(locationProvider.notifier).savedPlaceRead;
      await pumpEventQueue();
      return container;
    }

    Future<List<List<String>>> daysSentAt(DateTime now) async {
      final container = await at(now);
      final payload = container
          .listen(prayerWidgetPayloadProvider, (_, _) {})
          .read();
      return [for (final day in payload.schedule.split(';;')) day.split(';')];
    }

    test('the five from Fajr to Isha stay together', () async {
      // Isha moves from before midnight to after it, and back.
      for (final start in [
        tz.TZDateTime(paris, 2027, 5, 20, 12),
        tz.TZDateTime(paris, 2027, 7, 1, 12),
      ]) {
        for (final day in await daysSentAt(start)) {
          expect([
            for (final slot in day) slot.split('|').first.split(' ')[0],
          ], names);
        }
      }
    });

    test('before a late Isha the widget has the five of the evening', () async {
      final now = tz.TZDateTime(paris, 2027, 6, 21, 0, 1);
      final days = await daysSentAt(now);
      expect(days.first, hasLength(5));
      final isha = DateTime.fromMillisecondsSinceEpoch(
        int.parse(days.first.last.split('|')[1]),
      );
      expect(isha.isAfter(now), isTrue);

      final home = (await at(now)).listen(countdownProvider, (_, _) {}).read();
      expect(home.nextPrayerName, 'Isya');
      expect(home.nextPrayerAt!.isAtSameMomentAs(isha), isTrue);
    });
  });

  test('the Android widget keeps the days apart and its date up to date', () {
    const dir = 'android/app/src/main/kotlin/com/solatify/app/solatify/widget';
    final store = File('$dir/PrayerWidgetStore.kt').readAsStringSync();
    final provider = File('$dir/PrayerWidgetProvider.kt').readAsStringSync();
    expect(store, contains('if (entry.isEmpty()) day++'));
    expect(store, contains('slots.filter { it.day == slot.day }'));
    // Drawn again at midnight after the last prayer that it knows, too.
    expect(
      provider,
      contains('listOfNotNull(next?.epochMillis, data.nextDayStart(now))'),
    );
  });
}

class _Settings implements SettingsRepository {
  @override
  SettingsState getSettings() => const SettingsState(
    themeMode: ThemeMode.light,
    language: 'id',
    calculationMethod: 'MWL',
    onboardingCompleted: true,
    adhanNotificationsEnabled: true,
    prayerOffsets: {},
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Paris implements LocationRepository {
  @override
  Future<LocationEntity> getCachedLocation() async => const LocationEntity(
    latitude: 48.8566,
    longitude: 2.3522,
    city: 'Paris',
    country: 'France',
    timezoneName: 'Europe/Paris',
    isLoading: false,
  );

  @override
  Future<LocationEntity?> completeName(LocationEntity location) async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
