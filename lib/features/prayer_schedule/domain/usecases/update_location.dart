import '../entities/location_entity.dart';
import '../repositories/location_repository.dart';

class UpdateLocation {
  const UpdateLocation(this.repository);

  final LocationRepository repository;

  /// Finds the place by GPS and saves it. Null, with nothing saved, when
  /// [stillWanted] says that something else was chosen while it searched.
  Future<LocationEntity?> executeWithGPS({bool Function()? stillWanted}) async {
    final location = await repository.getCurrentLocation();
    if (stillWanted != null && !stillWanted()) return null;
    if (location != null) {
      await repository.cacheLocation(location);
      return location;
    }
    throw Exception('Gagal mendeteksi lokasi. Pastikan izin GPS aktif.');
  }

  Future<LocationEntity> executeWithManual(
    double lat,
    double lng,
    String city,
    String country, {
    String? timezoneName,
  }) async {
    final location = LocationEntity(
      latitude: lat,
      longitude: lng,
      city: city,
      country: country,
      timezoneName: timezoneName,
    );
    await repository.cacheLocation(location);
    return location;
  }
}
