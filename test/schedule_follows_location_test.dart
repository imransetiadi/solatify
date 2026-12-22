import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/utils/location_service.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/location_entity.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/prayer_times_state_entity.dart';
import 'package:solatify/features/prayer_schedule/domain/repositories/location_repository.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/prayer_times_provider.dart';
import 'package:timezone/timezone.dart' as tz;

const _phoenix = LocationEntity(
  latitude: 33.4484,
  longitude: -112.0740,
  city: 'Phoenix',
  country: 'Arizona, Amerika Serikat',
  timezoneName: 'America/Phoenix',
);

const _istanbul = OfflineCity(
  name: 'Istanbul',
  country: 'Turkey',
  latitude: 41.0082,
  longitude: 28.9784,
);

/// Reading the saved place and searching by GPS end when the test says so.
class _SlowPlaces implements LocationRepository {
  final saved = Completer<LocationEntity>();
  final gps = Completer<LocationEntity?>();
  final written = <String>[];

  @override
  Future<LocationEntity> getCachedLocation() => saved.future;

  @override
  Future<LocationEntity?> getCurrentLocation() => gps.future;

  @override
  Future<void> cacheLocation(LocationEntity location) async =>
      written.add(location.city);

  @override
  Future<LocationEntity?> completeName(LocationEntity location) async => null;
}

String? _zone(PrayerTimesStateEntity schedule) =>
    switch (schedule.todayTimes['subuh']) {
      final tz.TZDateTime time => time.location.name,
      _ => null,
    };

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  late Directory dir;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('schedule_follows_location');
    Hive.init(dir.path);
    await Hive.openBox<dynamic>(HiveService.settingsBoxName);
    await Hive.openBox<dynamic>(HiveService.locationBoxName);
  });

  tearDown(() async {
    await Hive.close();
    dir.deleteSync(recursive: true);
  });

  /// The zones of all schedules shown from now on.
  List<String?> follow(ProviderContainer container) {
    addTearDown(container.dispose);
    final zones = <String?>[];
    container.listen(
      prayerTimesProvider,
      (_, schedule) => zones.add(_zone(schedule)),
      fireImmediately: true,
    );
    return zones;
  }

  test('no times are shown until the saved place is read, then its own, '
      'never those of Jakarta', () async {
    final places = _SlowPlaces();
    final container = ProviderContainer(
      overrides: [locationRepositoryProvider.overrideWithValue(places)],
    );
    final zones = follow(container);
    await _settle();
    expect(zones, [null]);

    places.saved.complete(_phoenix);
    await _settle();
    expect(zones, [null, 'America/Phoenix']);
  });

  test('sixty starts of the app all end on the saved place', () async {
    // With the real database: about every thirtieth start used to end on the
    // times of Jakarta, when Hive tidied up its file after a write.
    await Hive.box<dynamic>(
      HiveService.locationBoxName,
    ).put('current', <String, dynamic>{
      'latitude': _phoenix.latitude,
      'longitude': _phoenix.longitude,
      'city': _phoenix.city,
      'country': _phoenix.country,
      'timezone': _phoenix.timezoneName,
    });
    for (var start = 0; start < 60; start++) {
      final container = ProviderContainer();
      final zones = follow(container);
      await _settle();
      expect(zones.toSet(), {null, 'America/Phoenix'}, reason: 'start $start');
    }
  });

  test('choosing another city shows the times there', () async {
    final places = _SlowPlaces()..saved.complete(_phoenix);
    final container = ProviderContainer(
      overrides: [locationRepositoryProvider.overrideWithValue(places)],
    );
    final zones = follow(container);
    await _settle();
    await container.read(locationProvider.notifier).setManualCity(_istanbul);
    expect(zones.last, 'Europe/Istanbul');
  });

  test('a city chosen while GPS is still searching stays', () async {
    final places = _SlowPlaces()..saved.complete(_phoenix);
    final container = ProviderContainer(
      overrides: [locationRepositoryProvider.overrideWithValue(places)],
    );
    follow(container);
    await _settle();
    final notifier = container.read(locationProvider.notifier);
    final search = notifier.updateLocationWithGPS();
    await _settle();
    await notifier.setManualCity(_istanbul);

    places.gps.complete(_phoenix);
    await search;
    final location = container.read(locationProvider);
    expect(location.city, 'Istanbul');
    expect(location.isLoading, isFalse);
    expect(places.written, ['Istanbul']);
  });

  test('nor does a GPS search that fails late put an error on it', () async {
    final places = _SlowPlaces()..saved.complete(_phoenix);
    final container = ProviderContainer(
      overrides: [locationRepositoryProvider.overrideWithValue(places)],
    );
    follow(container);
    await _settle();
    final notifier = container.read(locationProvider.notifier);
    final search = notifier.updateLocationWithGPS();
    await notifier.setManualCity(_istanbul);
    places.gps.completeError('GPS Timeout');
    expect(await search, isFalse);
    final location = container.read(locationProvider);
    expect(location.city, 'Istanbul');
    expect(location.errorMessage, isNull);
  });

  test('GPS alone still sets and saves the place', () async {
    final places = _SlowPlaces()
      ..saved.complete(_phoenix)
      ..gps.complete(
        const LocationEntity(
          latitude: -6.9175,
          longitude: 107.6191,
          city: 'Bandung',
          country: 'Jawa Barat, Indonesia',
        ),
      );
    final container = ProviderContainer(
      overrides: [locationRepositoryProvider.overrideWithValue(places)],
    );
    final zones = follow(container);
    await _settle();
    expect(
      await container.read(locationProvider.notifier).updateLocationWithGPS(),
      isTrue,
    );
    expect(container.read(locationProvider).city, 'Bandung');
    expect(places.written, ['Bandung']);
    expect(zones.last, 'Asia/Jakarta');
  });
}
