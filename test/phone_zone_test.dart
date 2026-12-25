@TestOn('linux || mac-os')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The prayer times of a city are the same wherever the phone is. A test runs
/// in the time zone of its computer, so this starts Dart once for each zone.
void main() {
  final flutter = Platform.environment['FLUTTER_ROOT'];
  final dart = '$flutter/bin/cache/dart-sdk/bin/dart';

  Future<List<String>> linesIn(String zone) async {
    final result = await Process.run(
      dart,
      [
        '--packages=.dart_tool/package_config.json',
        'test/support/phone_zone_probe.dart',
      ],
      environment: {'TZ': zone},
    );
    expect(result.exitCode, 0, reason: '${result.stderr}');
    return (result.stdout as String).trim().split('\n');
  }

  test(
    'a phone in another time zone changes no prayer time and no date',
    () async {
      final expected = await linesIn('UTC');
      expect(expected, hasLength(5 * 2 * 365 + 730));
      expect(expected.last, 'day 729 true');
      for (final zone in [
        // The clocks change at midnight.
        'Africa/Cairo',
        'America/Santiago',
        // West of Greenwich, and at two in the morning.
        'America/New_York',
        'Europe/London',
        // The furthest ahead.
        'Pacific/Kiritimati',
      ]) {
        final lines = await linesIn(zone);
        expect(lines, hasLength(expected.length));
        for (final (index, line) in lines.indexed) {
          expect(line, expected[index], reason: zone);
        }
      }
    },
    skip: File(dart).existsSync() ? false : 'Dart was not found',
  );
}
