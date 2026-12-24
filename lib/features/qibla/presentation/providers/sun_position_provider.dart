import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/features/qibla/domain/entities/sun_position.dart';
import 'package:solatify/features/qibla/presentation/providers/qibla_place_provider.dart';

/// The phone clock, replaceable in tests.
final qiblaClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// The sun at the place of the direction, recomputed while something listens. The
/// sun's direction can change by more than half a degree a minute when it is
/// high, so a value from when the screen was opened goes stale.
final sunPositionProvider = Provider.autoDispose<SunPosition>((ref) {
  final location = ref.watch(
    qiblaPlaceProvider.select((l) => (l.latitude, l.longitude)),
  );
  final timer = Timer(const Duration(seconds: 20), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return SunPosition.at(
    ref.watch(qiblaClockProvider)(),
    latitude: location.$1,
    longitude: location.$2,
  );
});
