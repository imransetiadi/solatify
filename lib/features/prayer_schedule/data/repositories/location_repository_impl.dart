import 'package:flutter/foundation.dart';
import 'package:solatify/core/utils/location_service.dart';

import '../../domain/entities/location_entity.dart';
import '../../domain/repositories/location_repository.dart';
import '../datasources/location_local_data_source.dart';
import '../prayer_timezone_service.dart';

typedef Geocode =
    Future<({String city, String country})?> Function(
      double latitude,
      double longitude,
    );

class LocationRepositoryImpl implements LocationRepository {
  const LocationRepositoryImpl({
    required this.localDataSource,
    this.geocode = LocationService.geocode,
  });

  final LocationLocalDataSource localDataSource;
  final Geocode geocode;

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
          return _describe(location.latitude, location.longitude, null);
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

  @override
  Future<LocationEntity?> getCurrentLocation() async {
    final pos = await LocationService.getCurrentPosition().timeout(
      const Duration(seconds: 15),
      onTimeout: () =>
          throw 'GPS Timeout: Lokasi gagal dideteksi dalam 15 detik.',
    );

    if (pos == null) return null;
    // The phone may have crossed a border since the app was started.
    await PrayerTimezoneService.loadDeviceTimezone();
    return locate(pos.latitude, pos.longitude);
  }

  /// Names a GPS position and settles its timezone.
  @visibleForTesting
  Future<LocationEntity> locate(double latitude, double longitude) async =>
      _describe(latitude, longitude, await geocode(latitude, longitude));

  @override
  Future<LocationEntity?> completeName(LocationEntity location) async {
    if (location.country.isNotEmpty) return null;
    final place = await geocode(location.latitude, location.longitude);
    if (place == null) return null;
    final countrySettlesZone =
        PrayerTimezoneService.countryTimezone(
          latitude: location.latitude,
          longitude: location.longitude,
          country: place.country,
        ) !=
        null;
    final named = LocationEntity(
      latitude: location.latitude,
      longitude: location.longitude,
      city: place.city,
      country: place.country,
      // Not the phone's zone of today: the user may have moved on since.
      timezoneName: countrySettlesZone ? null : location.timezoneName,
    );
    await cacheLocation(named);
    return named;
  }

  static LocationEntity _describe(
    double latitude,
    double longitude,
    ({String city, String country})? place,
  ) {
    final nearby = place == null
        ? LocationService.nearbyCity(latitude, longitude)
        : null;
    final country = place?.country ?? nearby?.country ?? '';
    return LocationEntity(
      latitude: latitude,
      longitude: longitude,
      city:
          place?.city ??
          nearby?.name ??
          'GPS ${latitude.toStringAsFixed(2)}, ${longitude.toStringAsFixed(2)}',
      country: country,
      timezoneName: PrayerTimezoneService.gpsTimezone(
        latitude: latitude,
        longitude: longitude,
        country: country,
      ),
    );
  }
}
