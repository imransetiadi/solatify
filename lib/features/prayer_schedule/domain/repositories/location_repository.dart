import '../entities/location_entity.dart';

abstract class LocationRepository {
  Future<LocationEntity> getCachedLocation();
  Future<void> cacheLocation(LocationEntity location);
  Future<LocationEntity?> getCurrentLocation();

  /// Looks up the name of a GPS place that could not be named when it was
  /// found. Null when it already has one or still cannot be looked up.
  Future<LocationEntity?> completeName(LocationEntity location);
}
