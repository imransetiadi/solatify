import 'package:flutter/foundation.dart';
import 'package:solatify/core/utils/location_service.dart';

import '../../domain/entities/location_entity.dart';
import '../../domain/entities/town.dart';
import '../../domain/repositories/location_repository.dart';
import '../datasources/location_local_data_source.dart';
import '../prayer_timezone_service.dart';

typedef Geocode =
    Future<({String city, String country})?> Function(
      double latitude,
      double longitude,
    );

typedef NearestTowns =
    Future<List<Town>> Function(double latitude, double longitude);

class LocationRepositoryImpl implements LocationRepository {
  const LocationRepositoryImpl({
    required this.localDataSource,
    required this.nearestTowns,
    required this.isEnglish,
    this.geocode = LocationService.geocode,
  });

  final LocationLocalDataSource localDataSource;
  final Geocode geocode;

  /// Names a place when [geocode] cannot, without internet.
  final NearestTowns nearestTowns;

  /// Whether that name is to be in English.
  final bool Function() isEnglish;

  @override
  Future<LocationEntity> getCachedLocation() async {
    try {
      final cached = await localDataSource.getCachedLocation();
      if (cached != null && cached.isNotEmpty) {
        final location = LocationEntity(
          latitude: (cached['latitude'] as num?)?.toDouble() ?? -6.2088,
          longitude: (cached['longitude'] as num?)?.toDouble() ?? 106.8456,
          city: cached['city']?.toString() ?? 'Jakarta',
          country: cached['country']?.toString() ?? 'Indonesia',
          timezoneName: cached['timezone']?.toString(),
        );
        // Saved by an older version under the name, and so the timezone, of
        // a city that may be a continent away.
        if (location.timezoneName == null &&
            LocationService.isNamedAfterDistantCity(
              location.latitude,
              location.longitude,
              city: location.city,
              country: location.country,
            )) {
          final repaired = await _nameByTown(
            location.latitude,
            location.longitude,
            phoneZone: PrayerTimezoneService.deviceTimezone,
          );
          await _noteLocation(repaired);
          return repaired;
        }
        return location;
      }
    } catch (e) {
      debugPrint('Error accessing cached location: $e');
    }
    return const LocationEntity(
      latitude: -6.2088,
      longitude: 106.8456,
      city: 'Jakarta',
      country: 'Indonesia',
      isAssumed: true,
    );
  }

  @override
  Future<void> cacheLocation(LocationEntity location) async {
    await localDataSource.cacheLocation({
      'latitude': location.latitude,
      'longitude': location.longitude,
      'city': location.city,
      'country': location.country,
      'timezone': location.timezoneName,
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  /// Saves the better name of a place, which can be found again when that fails.
  Future<void> _noteLocation(LocationEntity location) async {
    try {
      await cacheLocation(location);
    } catch (e) {
      debugPrint('Could not save the name of the place: $e');
    }
  }

  @override
  Future<LocationEntity?> getCurrentLocation() async {
    if (!await LocationService.ensureAccess()) return null;
    final pos = await LocationService.getCurrentPosition().timeout(
      const Duration(seconds: 15),
      onTimeout: () =>
          throw 'GPS Timeout: Lokasi gagal dideteksi dalam 15 detik.',
    );

    if (pos == null) return null;
    // The phone may have crossed a border since the app was started.
    await PrayerTimezoneService.loadDeviceTimezone().timeout(
      const Duration(seconds: 5),
      onTimeout: () {},
    );
    return locate(pos.latitude, pos.longitude);
  }

  /// Names a GPS position and settles its timezone.
  @visibleForTesting
  Future<LocationEntity> locate(double latitude, double longitude) async {
    final place = await geocode(latitude, longitude);
    if (place == null) {
      return _nameByTown(
        latitude,
        longitude,
        phoneZone: PrayerTimezoneService.deviceTimezone,
      );
    }
    return LocationEntity(
      latitude: latitude,
      longitude: longitude,
      city: place.city,
      country: place.country,
      timezoneName: PrayerTimezoneService.gpsTimezone(
        latitude: latitude,
        longitude: longitude,
        country: place.country,
      ),
    );
  }

  @override
  Future<LocationEntity?> completeName(LocationEntity location) async {
    if (location.country.isNotEmpty) return null;
    final place = await geocode(location.latitude, location.longitude);
    final LocationEntity named;
    if (place == null) {
      named = await _nameByTown(
        location.latitude,
        location.longitude,
        // Not the phone's zone of today: the user may have moved on since.
        phoneZone: location.timezoneName,
      );
      if (named.country.isEmpty) return null;
    } else {
      final countrySettlesZone =
          PrayerTimezoneService.countryTimezone(
            latitude: location.latitude,
            longitude: location.longitude,
            country: place.country,
          ) !=
          null;
      named = LocationEntity(
        latitude: location.latitude,
        longitude: location.longitude,
        city: place.city,
        country: place.country,
        timezoneName: countrySettlesZone ? null : location.timezoneName,
      );
    }
    await _noteLocation(named);
    return named;
  }

  /// Names a coordinate after the nearest town, or by its numbers where
  /// there is none.
  ///
  /// Near a border the nearest town may be across it and an hour away on the
  /// clock. With a town of [phoneZone], the clock the user reads, within
  /// reach the times stay on that clock.
  Future<LocationEntity> _nameByTown(
    double latitude,
    double longitude, {
    required String? phoneZone,
  }) async {
    final towns = await nearestTowns(latitude, longitude);
    final town = towns.firstOrNull;
    final english = isEnglish();
    final country = town?.area(isEnglish: english) ?? '';
    final onPhoneClock = towns.any(
      (town) => PrayerTimezoneService.sameClock(town.timezoneName, phoneZone),
    );
    return LocationEntity(
      latitude: latitude,
      longitude: longitude,
      city:
          town?.label(isEnglish: english) ??
          'GPS ${latitude.toStringAsFixed(2)}, ${longitude.toStringAsFixed(2)}',
      country: country,
      timezoneName: onPhoneClock
          ? phoneZone
          : town?.timezoneName ??
                PrayerTimezoneService.gpsTimezone(
                  latitude: latitude,
                  longitude: longitude,
                  country: country,
                ),
    );
  }
}
