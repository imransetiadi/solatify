import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/features/qibla/data/repositories/native_compass_qibla_heading_repository.dart';
import 'package:solatify/features/qibla/domain/entities/held_phone.dart';

double _radians(double degrees) => degrees * math.pi / 180;
double _degrees(double radians) => radians * 180 / math.pi;
double _apart(double a, double b) => ((a - b + 540) % 360 - 180).abs();

/// What Android sends for a phone whose user faces [facing], with the top edge
/// [raised] and the phone turned by [roll] about its long axis. As in
/// CompassStreamHandler.kt, from the axes of the phone in the world.
Map<String, double> _event(double facing, double raised, [double roll = 0]) {
  final (h, p, r) = (_radians(facing), _radians(raised), _radians(roll));
  final x = [math.cos(h), -math.sin(h), 0.0];
  final y = [math.cos(p) * math.sin(h), math.cos(p) * math.cos(h), math.sin(p)];
  final z = [
    -math.sin(p) * math.sin(h),
    -math.sin(p) * math.cos(h),
    math.cos(p),
  ];
  final screen = [
    for (var i = 0; i < 3; i++) math.cos(r) * z[i] + math.sin(r) * x[i],
  ];
  return {
    'heading': _degrees(math.atan2(y[0], y[1])) % 360,
    'backHeading': _degrees(math.atan2(-screen[0], -screen[1])) % 360,
    'raised': _degrees(math.atan2(y[2], screen[2])),
  };
}

double _heading(Map<String, double> event, HeldPhone phone) =>
    NativeCompassQiblaHeadingRepository.parseCompassEvent(
      event,
      phone: phone,
    ).degrees!;

void main() {
  test('the heading is where the user faces, from flat to past upright', () {
    for (final facing in [0.0, 100.0, 295.0]) {
      final phone = HeldPhone();
      for (var raised = -40.0; raised <= 135; raised += 5) {
        // Right at 90 degrees the top edge has no direction at all.
        expect(
          _apart(_heading(_event(facing, raised), phone), facing),
          lessThan(0.001),
          reason: 'facing $facing, raised by $raised',
        );
      }
      for (var raised = 135.0; raised >= -40; raised -= 5) {
        expect(
          _apart(_heading(_event(facing, raised), phone), facing),
          lessThan(0.001),
          reason: 'facing $facing, lowered to $raised',
        );
      }
    }
  });

  test('a phone that also leans to the side stays near it', () {
    for (final roll in [-15.0, 15.0]) {
      final phone = HeldPhone();
      for (var raised = 0.0; raised <= 130; raised += 5) {
        expect(
          _apart(_heading(_event(100, raised, roll), phone), 100),
          lessThan(raised < 70 ? 0.001 : 20),
          reason: 'raised by $raised, leaning $roll',
        );
      }
    }
  });

  test('it does not jump to and fro where the back takes over', () {
    final phone = HeldPhone();
    double at(double raised) =>
        phone.heading(top: 100, back: 110, raised: raised);
    expect(
      [
        for (final raised in <double>[68, 71, 68, 71, 62]) at(raised),
      ],
      [100, 110, 110, 110, 110],
    );
    expect(
      [
        for (final raised in <double>[59, 62, 69]) at(raised),
      ],
      [100, 100, 100],
    );
  });

  test('iOS sends only a heading, and a glitch is no direction', () {
    double? degrees(Map<String, Object?> event) =>
        NativeCompassQiblaHeadingRepository.parseCompassEvent(event).degrees;
    expect(degrees({'heading': 200.0, 'accuracy': 5.0}), 200);
    expect(
      degrees({'heading': 200.0, 'backHeading': double.nan, 'raised': 95.0}),
      200,
    );
    expect(
      degrees({'heading': double.nan, 'backHeading': 20.0, 'raised': 95.0}),
      isNull,
    );
  });

  test('each opening of the page starts anew', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = EventChannel('test/compass');
    const compass = NativeCompassQiblaHeadingRepository(channel: channel);
    final sent = [
      {'heading': 100.0, 'backHeading': 110.0, 'raised': 100.0},
      {'heading': 100.0, 'backHeading': 110.0, 'raised': 65.0},
    ];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockStreamHandler(
          channel,
          MockStreamHandler.inline(
            onListen: (_, sink) => sent.forEach(sink.success),
          ),
        );
    Future<List<double?>> seen(int count) async => [
      for (final heading in await compass.watchHeading().take(count).toList())
        heading.degrees,
    ];
    expect(await seen(2), [110, 110]);
    // Leaning from the start, the top edge counts.
    sent.removeAt(0);
    expect(await seen(1), [100]);
  }, timeout: const Timeout(Duration(seconds: 20)));

  test('Android sends the axes these tests are made of', () {
    final handler = File(
      'android/app/src/main/kotlin/com/solatify/app/solatify/qibla/'
      'CompassStreamHandler.kt',
    ).readAsStringSync();
    expect(
      handler,
      contains('trueHeading(-screenMatrix[2], -screenMatrix[5])'),
    );
    expect(
      handler,
      contains('atan2(screenMatrix[7].toDouble(), screenMatrix[8].toDouble())'),
    );
  });
}
