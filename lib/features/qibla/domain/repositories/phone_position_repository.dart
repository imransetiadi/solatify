import 'package:solatify/features/qibla/domain/entities/qibla_place.dart';

/// Where the phone is. Never asks the user for the permission: without it
/// there is no answer.
abstract class PhonePositionRepository {
  /// Found lately by any app on the phone. Costs no battery.
  Future<PhonePosition?> lastKnown();

  /// Measured now, which can take some seconds.
  Future<PhonePosition?> measure();

  /// Whether the user allows only an approximate position.
  Future<bool> isApproximateOnly();
}
