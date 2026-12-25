import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The sensors of Android measure against the device's own top edge. The
/// Qibla has to be shown against the top of the screen, which is another edge
/// on a rotated screen: 90 degrees off on tablets that are landscape by
/// nature. The code is Kotlin, so the axes it names are worked out here.
void main() {
  const folder = 'android/app/src/main/kotlin/com/solatify/app/solatify';
  final handler = File(
    '$folder/qibla/CompassStreamHandler.kt',
  ).readAsStringSync();

  /// Where each axis of the device points, on a flat device whose own top
  /// edge is turned towards [heading].
  double pointsTo(String axis, double heading) => switch (axis) {
    'AXIS_Y' => heading,
    'AXIS_X' => heading + 90,
    'AXIS_MINUS_Y' => heading + 180,
    'AXIS_MINUS_X' => heading + 270,
    _ => throw ArgumentError(axis),
  };

  /// The device axis that points to the top of the screen after
  /// `remapCoordinateSystem(R, x, y, out)`. Android puts the device's X on the
  /// axis [x] of the screen and its Y on [y].
  String newTop(String x, String y) {
    if (x == 'AXIS_Y') return 'AXIS_X';
    if (x == 'AXIS_MINUS_Y') return 'AXIS_MINUS_X';
    if (y == 'AXIS_Y') return 'AXIS_Y';
    if (y == 'AXIS_MINUS_Y') return 'AXIS_MINUS_Y';
    throw ArgumentError('$x $y');
  }

  (String, String) axesFor(int rotation) {
    final match = RegExp(
      'Surface\\.ROTATION_$rotation -> \\{\\s*'
      r'x = SensorManager\.(\w+)\s*y = SensorManager\.(\w+)',
    ).firstMatch(handler);
    return (match!.group(1)!, match.group(2)!);
  }

  for (final rotation in [90, 180, 270]) {
    test('on a screen rotated by $rotation degrees', () {
      final (x, y) = axesFor(rotation);
      for (final heading in [0.0, 30.0, 295.0]) {
        final shown = pointsTo(newTop(x, y), heading) % 360;
        // A screen rotated by r has its top r degrees clockwise of the
        // device's own top.
        final wanted = (heading + rotation) % 360;
        expect(shown, closeTo(wanted, 1e-9));
      }
    });
  }

  test('the heading is read after the axes are turned', () {
    expect(handler, contains('trueHeading(screenMatrix[1], screenMatrix[4])'));
    expect(
      File('$folder/MainActivity.kt').readAsStringSync(),
      contains('CompassStreamHandler(applicationContext, ::screenRotation)'),
    );
  });
}
