import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/localization/app_localizations.dart';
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

class _Compass implements QiblaHeadingRepository {
  const _Compass();

  @override
  Stream<QiblaHeading> watchHeading({double? latitude, double? longitude}) =>
      Stream.value(const QiblaHeading(degrees: 0));
}

class _Phone implements PhonePositionRepository {
  _Phone({this.known, this.here, this.approximateOnly = false});

  PhonePosition? known;
  FutureOr<PhonePosition?> here;
  bool approximateOnly;
  int measured = 0;

  @override
  Future<PhonePosition?> lastKnown() async => known;

  @override
  Future<PhonePosition?> measure() async {
    measured++;
    return here;
  }

  @override
  Future<bool> isApproximateOnly() async => approximateOnly;
}

class _SavedPlace implements LocationRepository {
  const _SavedPlace(this.place);

  final LocationEntity place;

  @override
  Future<LocationEntity> getCachedLocation() async => place;

  @override
  Future<LocationEntity?> completeName(LocationEntity location) async => null;

  @override
  Future<void> cacheLocation(LocationEntity location) async {}

  @override
  Future<LocationEntity?> getCurrentLocation() async => null;
}

/// As in the list of towns: 500 metres north of the Kaaba.
const _makkah = LocationEntity(
  latitude: 21.427,
  longitude: 39.826,
  city: 'Makkah',
  country: 'Arab Saudi',
);
const _bandung = LocationEntity(
  latitude: -6.9147,
  longitude: 107.6098,
  city: 'Bandung',
  country: 'Indonesia',
);
const _madinah = LocationEntity(
  latitude: 24.469,
  longitude: 39.614,
  city: 'Madinah',
  country: 'Arab Saudi',
);

/// 4 kilometres from the Kaaba, which is west-north-west of there.
const _aziziyah = PhonePosition(
  latitude: 21.409,
  longitude: 39.865,
  accuracyMeters: 20,
);
const _london = PhonePosition(
  latitude: 51.5074,
  longitude: -0.1278,
  accuracyMeters: 20,
);

Future<void> _open(
  WidgetTester tester,
  _Phone phone, {
  LocationEntity saved = _makkah,
  String language = 'id',
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        qiblaHeadingRepositoryProvider.overrideWithValue(const _Compass()),
        phonePositionRepositoryProvider.overrideWithValue(phone),
        locationRepositoryProvider.overrideWithValue(_SavedPlace(saved)),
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
    ),
  );
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  test('one point of the town is no guide within Makkah', () {
    expect(QiblaPlace.isNear(21.427, 39.826), isTrue);
    expect(QiblaPlace.isNear(21.490, 39.186), isTrue, reason: 'Jeddah');
    expect(QiblaPlace.isNear(24.469, 39.614), isFalse, reason: 'Madinah');
    expect(QiblaPlace.isNear(-6.2, 106.8), isFalse, reason: 'Jakarta');
    expect(
      QiblaPlace.metersToKaaba(24.469, 39.614),
      closeTo(339400, 1000),
      reason: 'Madinah',
    );
  });

  test('a rough position can turn the direction', () {
    PhonePosition aziziyah(double accuracy) => PhonePosition(
      latitude: 21.409,
      longitude: 39.865,
      accuracyMeters: accuracy,
    );
    expect(QiblaPlace.possibleError(aziziyah(20)), lessThan(1));
    expect(QiblaPlace.possibleError(aziziyah(2000)), closeTo(28, 1));
    expect(QiblaPlace.possibleError(aziziyah(5000)), 180);
  });

  testWidgets('in Makkah the needle points from where the phone is', (
    tester,
  ) async {
    await _open(tester, _Phone(here: _aziziyah));
    expect(find.text('Posisimu saat ini'), findsOneWidget);
    expect(find.text('Kiblat: 290,5° dari Utara'), findsOneWidget);
    expect(find.byType(QiblaNeedlePaint), findsOneWidget);
    expect(find.textContaining('Makkah'), findsNothing);
  });

  testWidgets('no needle while the position is being looked for', (
    tester,
  ) async {
    final answer = Completer<PhonePosition?>();
    await _open(tester, _Phone(here: answer.future));
    expect(find.text('Mencari posisimu'), findsOneWidget);
    expect(find.byType(QiblaNeedlePaint), findsNothing);
    expect(find.textContaining('dari Utara'), findsNothing);
    answer.complete(_aziziyah);
    await tester.pump();
    await tester.pump();
    expect(find.byType(QiblaNeedlePaint), findsOneWidget);
  });

  testWidgets('no needle without a position, until it is found', (
    tester,
  ) async {
    final phone = _Phone();
    await _open(tester, phone);
    expect(find.text('Posisimu belum ditemukan'), findsOneWidget);
    expect(find.textContaining('masjid terdekat'), findsOneWidget);
    expect(find.byType(QiblaNeedlePaint), findsNothing);
    expect(find.textContaining('Putar'), findsNothing);

    phone.here = _aziziyah;
    await tester.tap(find.text('Cari posisi lagi'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Kiblat: 290,5° dari Utara'), findsOneWidget);
  });

  testWidgets('no needle from a rough position', (tester) async {
    const rough = PhonePosition(
      latitude: 21.409,
      longitude: 39.865,
      accuracyMeters: 2000,
    );
    await _open(tester, _Phone(here: rough), language: 'en');
    expect(find.text('Your position is too rough'), findsOneWidget);
    expect(find.text('Find my position again'), findsOneWidget);
    expect(find.byType(QiblaNeedlePaint), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await _open(
      tester,
      _Phone(here: rough, approximateOnly: true),
      language: 'en',
    );
    expect(find.textContaining('Allow Solatify the precise'), findsOneWidget);
    expect(find.text('Open Settings'), findsOneWidget);
  });

  testWidgets('the position is measured again when asked for', (tester) async {
    final phone = _Phone(here: _aziziyah);
    await _open(tester, phone);
    // Now north of the Kaaba.
    phone.here = const PhonePosition(latitude: 21.46, longitude: 39.8262);
    await tester.tap(find.byTooltip('Cari posisi lagi'));
    await tester.pump();
    await tester.pump();
    expect(phone.measured, 2);
    expect(find.text('Kiblat: 180,0° dari Utara'), findsOneWidget);
  });

  testWidgets('at home the saved place serves, without GPS', (tester) async {
    final phone = _Phone(
      known: const PhonePosition(latitude: -6.9, longitude: 107.6),
      here: _london,
    );
    await _open(tester, phone, saved: _bandung);
    expect(find.text('Bandung, Indonesia'), findsOneWidget);
    expect(find.textContaining('Kiblat: 295,'), findsOneWidget);
    expect(phone.measured, 0);
  });

  testWidgets('on a journey the direction is that of the phone', (
    tester,
  ) async {
    await _open(
      tester,
      _Phone(known: _london, here: _london),
      saved: _bandung,
    );
    expect(find.text('Posisimu saat ini'), findsOneWidget);
    expect(find.text('Kiblat: 119,0° dari Utara'), findsOneWidget);
  });

  testWidgets('back home a position of the journey is not used', (
    tester,
  ) async {
    final phone = _Phone(
      known: _london,
      here: const PhonePosition(latitude: -6.9, longitude: 107.6),
    );
    await _open(tester, phone, saved: _bandung);
    expect(phone.measured, 1);
    expect(find.text('Bandung, Indonesia'), findsOneWidget);
  });

  testWidgets('last seen on a journey and not found now, the page says for '
      'which town the needle is', (tester) async {
    final phone = _Phone(known: _london);
    for (final (language, words) in [
      (
        'id',
        'HP-mu tampaknya sedang tidak di Bandung. Arah ini berlaku untuk '
            'Bandung.',
      ),
      (
        'en',
        'Your phone does not seem to be in Bandung now. This direction holds '
            'for Bandung.',
      ),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await _open(tester, phone, saved: _bandung, language: language);
      expect(find.text('Bandung, Indonesia'), findsOneWidget);
      expect(find.byType(QiblaNeedlePaint), findsOneWidget);
      expect(find.text(words), findsOneWidget);
    }

    phone.here = _london;
    await tester.tap(find.text('Find my position again'));
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('Your position now'), findsOneWidget);
    expect(find.textContaining('This direction holds'), findsNothing);
  });

  testWidgets('from Madinah a short journey is enough', (tester) async {
    // 60 kilometres east of the city the qibla is 10 degrees further west.
    const east = PhonePosition(latitude: 24.47, longitude: 40.2);
    await _open(
      tester,
      _Phone(known: east, here: east),
      saved: _madinah,
    );
    expect(find.text('Posisimu saat ini'), findsOneWidget);
    expect(find.text('Kiblat: 186,5° dari Utara'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    final phone = _Phone(
      known: const PhonePosition(latitude: 24.42, longitude: 39.7),
    );
    await _open(tester, phone, saved: _madinah);
    expect(find.text('Madinah, Arab Saudi'), findsOneWidget);
    expect(phone.measured, 0, reason: 'at the edge of the city');
  });

  test('when the direction of the saved place says nothing', () {
    QiblaPlace saved(LocationEntity place) => QiblaPlace(
      latitude: place.latitude,
      longitude: place.longitude,
      status: QiblaPlaceStatus.saved,
    );
    PhonePosition at(double latitude, double longitude) =>
        PhonePosition(latitude: latitude, longitude: longitude);

    // Towards the Kaaba nothing turns, to the side it does.
    expect(saved(_madinah).isElsewhere(at(23.9, 39.64)), isFalse);
    expect(saved(_madinah).isElsewhere(at(24.47, 39.9)), isTrue);
    // Bandung and Jakarta share a direction, not Bandung and Surabaya.
    expect(saved(_bandung).isElsewhere(at(-6.5, 107.0)), isFalse);
    expect(saved(_bandung).isElsewhere(at(-7.26, 112.75)), isTrue);
    // On both sides of the line where the qibla is north.
    const south = LocationEntity(
      latitude: -20,
      longitude: 39.9,
      city: 'S',
      country: '',
    );
    expect(saved(south).isElsewhere(at(-20, 39.7)), isFalse);
  });

  testWidgets('just west of north is 0 degrees, not 360', (tester) async {
    await _open(
      tester,
      _Phone(),
      saved: const LocationEntity(
        latitude: -20,
        longitude: 39.8265,
        city: 'Selatan',
        country: 'Uji',
      ),
    );
    expect(find.text('Kiblat: 0,0° dari Utara'), findsOneWidget);
    expect(find.text('0°'), findsWidgets);
    expect(find.text('360°'), findsNothing);
  });
}
