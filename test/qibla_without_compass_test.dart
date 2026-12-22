import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/features/qibla/domain/entities/qibla_heading.dart';
import 'package:solatify/features/qibla/domain/repositories/qibla_heading_repository.dart';
import 'package:solatify/features/qibla/presentation/providers/qibla_heading_provider.dart';
import 'package:solatify/features/qibla/presentation/screens/qibla_screen.dart';
import 'package:solatify/features/qibla/presentation/widgets/qibla_without_compass.dart';

class _FakeCompass implements QiblaHeadingRepository {
  _FakeCompass(this.stream);

  final Stream<QiblaHeading> stream;

  @override
  Stream<QiblaHeading> watchHeading({double? latitude, double? longitude}) =>
      stream;
}

Widget _app(Stream<QiblaHeading> compass, {String language = 'id'}) =>
    ProviderScope(
      overrides: [
        qiblaHeadingRepositoryProvider.overrideWithValue(_FakeCompass(compass)),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        locale: Locale(language),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const QiblaScreen(),
      ),
    );

/// How far the needle is turned from the top of the phone, in degrees.
double _needleDegrees(WidgetTester tester) {
  final rotation = tester.widget<AnimatedRotation>(
    find.ancestor(
      of: find.byType(QiblaNeedlePaint),
      matching: find.byType(AnimatedRotation),
    ),
  );
  return (rotation.turns * 360) % 360;
}

double _dialDegrees(WidgetTester tester) {
  final rotation = tester.widget<AnimatedRotation>(
    find.ancestor(
      of: find.byType(CompassDialPaint),
      matching: find.byType(AnimatedRotation),
    ),
  );
  return (rotation.turns * 360) % 360;
}

void main() {
  // The default location is Jakarta: the Qibla is 295° from North.
  const noCompass = QiblaHeading(degrees: null);

  testWidgets('without a compass it never says where the phone points', (
    tester,
  ) async {
    await tester.pumpWidget(_app(Stream.value(noCompass)));
    await tester.pumpAndSettle();

    expect(find.text('Sensor kompas tidak tersedia'), findsOneWidget);
    expect(find.text('Arah HP'), findsNothing);
    expect(find.textContaining('Putar'), findsNothing);
    expect(find.textContaining('Menghadap Kiblat'), findsNothing);
    expect(find.textContaining('imulasi'), findsNothing);
    expect(find.byType(Slider), findsNothing);
  });

  testWidgets('without a compass the dial is fixed with North on top', (
    tester,
  ) async {
    await tester.pumpWidget(_app(Stream.value(noCompass)));
    await tester.pumpAndSettle();

    expect(find.text('Arahkan sisi atas HP ke Utara'), findsOneWidget);
    expect(_dialDegrees(tester), 0);
    expect(_needleDegrees(tester), closeTo(295.2, 0.2));
    expect(find.text('295°'), findsOneWidget);
    expect(find.text('Barat Laut'), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        RegExp('Kiblat 295 derajat searah jarum jam dari Utara'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('English text and a 320 px phone with large letters fit', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(_app(Stream.value(noCompass), language: 'en'));
    await tester.pumpAndSettle();

    expect(find.text('Compass not available'), findsOneWidget);
    expect(find.text('Point the top of the phone North'), findsOneWidget);
    expect(find.text('Northwest'), findsOneWidget);
    expect(find.text('Phone'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a compass that starts late takes over from the fixed dial', (
    tester,
  ) async {
    final compass = StreamController<QiblaHeading>();
    addTearDown(compass.close);
    await tester.pumpWidget(_app(compass.stream));
    // Nothing arrives within the sensor timeout.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.byType(QiblaWithoutCompassSteps), findsOneWidget);

    compass.add(const QiblaHeading(degrees: 295));
    await tester.pumpAndSettle();
    expect(find.byType(QiblaWithoutCompassSteps), findsNothing);
    expect(find.text('Arah HP'), findsOneWidget);
    expect(find.text('Menghadap Kiblat ✓'), findsOneWidget);

    // The compass is lost again: the "facing Qibla" tick must go with it.
    compass.add(noCompass);
    await tester.pumpAndSettle();
    expect(find.text('Menghadap Kiblat ✓'), findsNothing);
    expect(find.byType(QiblaWithoutCompassSteps), findsOneWidget);
    expect(_needleDegrees(tester), closeTo(295.2, 0.2));
  });

  test('compass point names', () {
    String id(double bearing) => compassPointName(bearing, isEnglish: false);
    expect(id(0), 'Utara');
    expect(id(22), 'Utara');
    expect(id(23), 'Timur Laut');
    expect(id(58.5), 'Timur Laut'); // New York
    expect(id(119), 'Tenggara'); // London
    expect(id(295.2), 'Barat Laut'); // Jakarta
    expect(id(350), 'Utara');
    expect(id(360), 'Utara');
    expect(compassPointName(225, isEnglish: true), 'Southwest');
  });
}
