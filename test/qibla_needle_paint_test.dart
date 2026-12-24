import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/location_entity.dart';
import 'package:solatify/features/prayer_schedule/domain/repositories/location_repository.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/qibla/domain/entities/qibla_heading.dart';
import 'package:solatify/features/qibla/domain/entities/qibla_place.dart';
import 'package:solatify/features/qibla/domain/repositories/phone_position_repository.dart';
import 'package:solatify/features/qibla/domain/repositories/qibla_heading_repository.dart';
import 'package:solatify/features/qibla/presentation/providers/qibla_heading_provider.dart';
import 'package:solatify/features/qibla/presentation/providers/qibla_place_provider.dart';
import 'package:solatify/features/qibla/presentation/screens/qibla_screen.dart';

import 'support/painted.dart';

class _Compass implements QiblaHeadingRepository {
  final headings = StreamController<QiblaHeading>.broadcast();

  @override
  Stream<QiblaHeading> watchHeading({double? latitude, double? longitude}) =>
      headings.stream;
}

class _NoPosition implements PhonePositionRepository {
  @override
  Future<PhonePosition?> lastKnown() async => null;

  @override
  Future<PhonePosition?> measure() async => null;

  @override
  Future<bool> isApproximateOnly() async => false;
}

class _Bandung implements LocationRepository {
  @override
  Future<LocationEntity> getCachedLocation() async => const LocationEntity(
    latitude: -6.9147,
    longitude: 107.6098,
    city: 'Bandung',
    country: 'Indonesia',
  );

  @override
  Future<LocationEntity?> completeName(LocationEntity location) async => null;

  @override
  Future<void> cacheLocation(LocationEntity location) async {}

  @override
  Future<LocationEntity?> getCurrentLocation() async => null;
}

void main() {
  testWidgets('while the needle turns, neither the page nor the dial is '
      'painted again', (tester) async {
    final compass = _Compass();
    addTearDown(compass.headings.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          qiblaHeadingRepositoryProvider.overrideWithValue(compass),
          phonePositionRepositoryProvider.overrideWithValue(_NoPosition()),
          locationRepositoryProvider.overrideWithValue(_Bandung()),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const QiblaScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    compass.headings.add(const QiblaHeading(degrees: 10));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }

    expect(find.text('10°'), findsOneWidget);

    compass.headings.add(const QiblaHeading(degrees: 60));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final painted = await paintedDuring(
      () => tester.pump(const Duration(milliseconds: 16)),
    );

    expect(painted, contains(RenderTransform));
    expect(painted, isNot(contains(RenderCustomPaint)));
    expect(painted, hasLength(lessThan(20)), reason: '$painted');
  });
}
