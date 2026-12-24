import 'package:geolocator/geolocator.dart';
import 'package:solatify/core/utils/location_service.dart';
import 'package:solatify/features/qibla/domain/entities/qibla_place.dart';
import 'package:solatify/features/qibla/domain/repositories/phone_position_repository.dart';

class GpsPhonePositionRepository implements PhonePositionRepository {
  const GpsPhonePositionRepository();

  /// An older one says little about where the phone is now.
  static const _maxAge = Duration(days: 1);

  @override
  Future<PhonePosition?> lastKnown() async {
    final position = await LocationService.getLastKnownPosition();
    if (position == null) return null;
    final age = DateTime.now().difference(position.timestamp);
    return age > _maxAge ? null : _toEntity(position);
  }

  @override
  Future<PhonePosition?> measure() async {
    final position = await LocationService.getCurrentPosition();
    return position == null ? null : _toEntity(position);
  }

  @override
  Future<bool> isApproximateOnly() => LocationService.isApproximateOnly();

  static PhonePosition _toEntity(Position position) => PhonePosition(
    latitude: position.latitude,
    longitude: position.longitude,
    accuracyMeters: position.accuracy,
  );
}
