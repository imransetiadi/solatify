import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/database/hive_constants.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/core/utils/location_service.dart';
import 'package:solatify/features/mosque/presentation/screens/nearby_mosque_screen.dart';
import 'package:solatify/features/prayer_schedule/data/datasources/location_local_data_source.dart';
import 'package:solatify/features/prayer_schedule/data/repositories/location_repository_impl.dart';

/// What the phone answers, numbered as the location plugin does.
const _denied = 0, _deniedForever = 1, _whileInUse = 2;

void main() {
  late int permission, answer, questions;
  var thinking = Duration.zero;
  var serviceEnabled = true;

  setUp(() async {
    await initializeDateFormatting('id_ID', null);
    await initializeDateFormatting('en_US', null);
    // In memory: the page saves while the clock of the test stands still.
    for (final name in [
      HiveService.settingsBoxName,
      HiveService.locationBoxName,
      HiveConstants.mosqueCacheBox,
    ]) {
      await Hive.openBox<dynamic>(name, bytes: Uint8List(0));
    }
    permission = _denied;
    answer = _denied;
    questions = 0;
    serviceEnabled = true;
    thinking = Duration.zero;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter.baseflow.com/geolocator'),
          (call) async {
            switch (call.method) {
              case 'isLocationServiceEnabled':
                return serviceEnabled;
              case 'checkPermission':
                return permission;
              case 'requestPermission':
                questions++;
                await Future<void>.delayed(thinking);
                if (answer == _whileInUse) permission = answer;
                return answer;
              case 'getCurrentPosition':
                return {'latitude': 1.3521, 'longitude': 103.8198};
            }
            return null;
          },
        );
  });

  tearDown(Hive.close);

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const NearbyMosqueScreen(),
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> leaveAndComeBack(WidgetTester tester) async {
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await settle(tester);
  }

  testWidgets('a refusal is respected until the button is pressed', (
    tester,
  ) async {
    await open(tester);
    expect(questions, 1);
    expect(find.text('Izinkan Lokasi'), findsOneWidget);

    // It came back at once when the app was opened again.
    await leaveAndComeBack(tester);
    expect(questions, 1);

    // And when the page was opened again.
    await tester.pumpWidget(const SizedBox());
    await open(tester);
    expect(questions, 1);

    // The button asks. Android tells only here that it was the last time.
    answer = _deniedForever;
    await tester.tap(find.text('Izinkan Lokasi'));
    await settle(tester);
    expect(questions, 2);
    expect(find.text('Buka Pengaturan'), findsOneWidget);

    // Nothing was changed in the settings of the phone.
    await leaveAndComeBack(tester);
    expect(find.text('Buka Pengaturan'), findsOneWidget);
    expect(questions, 2);

    // Allowed there.
    permission = _whileInUse;
    await leaveAndComeBack(tester);
    expect(find.text('GPS: 1.3521, 103.8198'), findsOneWidget);
    expect(find.text('Buka Pengaturan'), findsNothing);
    expect(questions, 2);
  });

  testWidgets('a saved city is not called a GPS position', (tester) async {
    await open(tester);
    expect(find.text('Jakarta, Indonesia'), findsOneWidget);
    expect(find.textContaining('GPS:'), findsNothing);
  });

  testWidgets('a refusal elsewhere counts too', (tester) async {
    await tester.runAsync(LocationService.ensureAccess);
    expect(questions, 1);
    await open(tester);
    expect(questions, 1);
    expect(find.text('Izinkan Lokasi'), findsOneWidget);
  });

  testWidgets('with GPS turned on later the page searches again', (
    tester,
  ) async {
    serviceEnabled = false;
    permission = _whileInUse;
    await open(tester);
    expect(find.text('Aktifkan GPS'), findsOneWidget);
    serviceEnabled = true;
    await leaveAndComeBack(tester);
    expect(find.text('GPS: 1.3521, 103.8198'), findsOneWidget);
    expect(questions, 0);
  });

  testWidgets('time to answer the question does not count as a slow GPS', (
    tester,
  ) async {
    // The search for the position itself may take 15 seconds.
    thinking = const Duration(seconds: 40);
    answer = _whileInUse;
    String? city;
    LocationRepositoryImpl(
      localDataSource: const LocationLocalDataSourceImpl(),
      geocode: (latitude, longitude) async =>
          (city: 'Singapura', country: 'Singapura'),
      nearestTowns: (latitude, longitude) async => const [],
      isEnglish: () => false,
    ).getCurrentLocation().then((location) => city = location?.city);
    await tester.pump(thinking);
    await settle(tester);
    expect(city, 'Singapura');
    expect(questions, 1);
  });
}
