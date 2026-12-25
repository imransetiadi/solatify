import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/utils/while_visible.dart';
import 'package:solatify/features/qibla/data/repositories/native_compass_qibla_heading_repository.dart';
import 'package:solatify/features/qibla/domain/entities/qibla_heading.dart';
import 'package:solatify/features/qibla/domain/repositories/qibla_heading_repository.dart';
import 'package:solatify/features/qibla/presentation/providers/qibla_place_provider.dart';

final qiblaHeadingRepositoryProvider = Provider<QiblaHeadingRepository>(
  (ref) => const NativeCompassQiblaHeadingRepository(),
);

/// Auto-disposed so the compass sensors stop as soon as the Qibla screen is
/// left, instead of running in the background for the rest of the session.
/// They stop too while the app is left on the Qibla screen.
final qiblaHeadingProvider = StreamProvider.autoDispose<QiblaHeading>((ref) {
  final location = ref.watch(
    qiblaPlaceProvider.select((l) => (l.latitude, l.longitude)),
  );
  final repository = ref.watch(qiblaHeadingRepositoryProvider);
  return whileVisible(
    () =>
        repository.watchHeading(latitude: location.$1, longitude: location.$2),
  );
});
