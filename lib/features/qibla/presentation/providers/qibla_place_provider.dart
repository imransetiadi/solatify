import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/qibla/data/repositories/gps_phone_position_repository.dart';
import 'package:solatify/features/qibla/domain/entities/qibla_place.dart';
import 'package:solatify/features/qibla/domain/repositories/phone_position_repository.dart';

final phonePositionRepositoryProvider = Provider<PhonePositionRepository>(
  (ref) => const GpsPhonePositionRepository(),
);

/// The saved place serves for the direction nearly everywhere. The phone
/// measures its own position where that place is not good enough: near the
/// Kaaba, and on a journey while the prayer times are still those of home.
class QiblaPlaceNotifier extends StateNotifier<QiblaPlace> {
  QiblaPlaceNotifier(
    this._positions, {
    required double latitude,
    required double longitude,
  }) : _saved = QiblaPlace(
         latitude: latitude,
         longitude: longitude,
         status: QiblaPlaceStatus.saved,
         isNearKaaba: QiblaPlace.isNear(latitude, longitude),
       ),
       super(
         QiblaPlace(
           latitude: latitude,
           longitude: longitude,
           status: QiblaPlace.isNear(latitude, longitude)
               ? QiblaPlaceStatus.measuring
               : QiblaPlaceStatus.saved,
           isNearKaaba: QiblaPlace.isNear(latitude, longitude),
         ),
       ) {
    _settle();
  }

  final PhonePositionRepository _positions;
  final QiblaPlace _saved;

  static const _freshFor = Duration(minutes: 1);
  final Stopwatch _sinceMeasured = Stopwatch();
  int _latestRun = 0;

  /// For when the app comes back to the front: the user may have moved.
  Future<void> refresh() async {
    if (state.status == QiblaPlaceStatus.measuring) return;
    if (state.status == QiblaPlaceStatus.measured &&
        _sinceMeasured.elapsed < _freshFor) {
      return;
    }
    await _settle();
  }

  /// For when the user asks for it.
  Future<void> measureAgain() => _settle();

  Future<void> _settle() async {
    final run = ++_latestRun;
    bool outdated() => !mounted || run != _latestRun;

    var isNear = _saved.isNearKaaba;
    if (!isNear) {
      final known = await _positions.lastKnown();
      if (outdated()) return;
      if (known == null || !_isElsewhere(known)) {
        state = _saved;
        return;
      }
      isNear = QiblaPlace.isNear(known.latitude, known.longitude);
    }

    state = _without(QiblaPlaceStatus.measuring, isNear: isNear);
    final here = await _positions.measure();
    if (outdated()) return;
    if (here == null) {
      state = isNear
          ? _without(QiblaPlaceStatus.notFound, isNear: true)
          : _saved;
      return;
    }
    if (!_saved.isNearKaaba && !_isElsewhere(here)) {
      state = _saved;
      return;
    }
    if (QiblaPlace.possibleError(here) > QiblaPlace.toleratedDegrees) {
      final approximate = await _positions.isApproximateOnly();
      if (outdated()) return;
      state = _without(
        approximate ? QiblaPlaceStatus.approximateOnly : QiblaPlaceStatus.rough,
        isNear: true,
      );
      return;
    }
    _sinceMeasured
      ..reset()
      ..start();
    state = QiblaPlace(
      latitude: here.latitude,
      longitude: here.longitude,
      status: QiblaPlaceStatus.measured,
      isNearKaaba: QiblaPlace.isNear(here.latitude, here.longitude),
    );
  }

  /// Whether the saved place says nothing about the direction at [position].
  bool _isElsewhere(PhonePosition position) =>
      QiblaPlace.isNear(position.latitude, position.longitude) ||
      QiblaPlace.metersBetween(
            position.latitude,
            position.longitude,
            _saved.latitude,
            _saved.longitude,
          ) >
          QiblaPlace.awayMeters;

  QiblaPlace _without(QiblaPlaceStatus status, {required bool isNear}) =>
      QiblaPlace(
        latitude: _saved.latitude,
        longitude: _saved.longitude,
        status: status,
        isNearKaaba: isNear,
      );
}

/// Auto-disposed, so that the position is measured anew each time the Qibla
/// screen is opened.
final qiblaPlaceProvider =
    StateNotifierProvider.autoDispose<QiblaPlaceNotifier, QiblaPlace>((ref) {
      final saved = ref.watch(
        locationProvider.select((l) => (l.latitude, l.longitude)),
      );
      return QiblaPlaceNotifier(
        ref.watch(phonePositionRepositoryProvider),
        latitude: saved.$1,
        longitude: saved.$2,
      );
    });
