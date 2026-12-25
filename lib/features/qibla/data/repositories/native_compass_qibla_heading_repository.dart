import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:solatify/features/qibla/domain/entities/held_phone.dart';
import 'package:solatify/features/qibla/domain/entities/qibla_heading.dart';
import 'package:solatify/features/qibla/domain/repositories/qibla_heading_repository.dart';

/// Reads the compass through the app's own `solatify/compass` event channel
/// (AppDelegate on iOS, CompassStreamHandler on Android).
///
/// This replaces the unmaintained flutter_compass_v2 plugin, which crashed
/// iOS debug builds at launch, started motion updates at app start, and
/// ignored magnetic declination on Android. The native side only runs the
/// sensors while this stream has a listener.
class NativeCompassQiblaHeadingRepository implements QiblaHeadingRepository {
  const NativeCompassQiblaHeadingRepository({EventChannel? channel})
    : _channel = channel ?? NativeCompassQiblaHeadingRepository.channel;

  static const channel = EventChannel('solatify/compass');

  final EventChannel _channel;

  @override
  Stream<QiblaHeading> watchHeading({double? latitude, double? longitude}) {
    final phone = HeldPhone();
    return _channel
        .receiveBroadcastStream({'latitude': latitude, 'longitude': longitude})
        .map((event) => parseCompassEvent(event, phone: phone))
        .transform(
          StreamTransformer<QiblaHeading, QiblaHeading>.fromHandlers(
            handleError: (error, stackTrace, sink) {
              // No compass (e.g. emulators) or the platform refused: report
              // "no heading" so the screen shows its fallback view.
              debugPrint('Compass unavailable: $error');
              sink.add(const QiblaHeading(degrees: null));
            },
          ),
        );
  }

  @visibleForTesting
  static QiblaHeading parseCompassEvent(dynamic event, {HeldPhone? phone}) {
    if (event is! Map) return const QiblaHeading(degrees: null);
    // A sensor glitch can report NaN or infinity; that is "no heading", not
    // an angle the needle should be rotated to.
    double? finite(String key) => switch (event[key]) {
      final num value when value.isFinite => value.toDouble(),
      _ => null,
    };
    final top = finite('heading');
    // Only Android sends these. iOS works out the heading by itself.
    final back = finite('backHeading');
    final raised = finite('raised');
    final heading = top != null && back != null && raised != null
        ? (phone ?? HeldPhone()).heading(top: top, back: back, raised: raised)
        : top;
    return QiblaHeading(
      degrees: heading == null ? null : heading % 360,
      accuracy: finite('accuracy'),
    );
  }
}
