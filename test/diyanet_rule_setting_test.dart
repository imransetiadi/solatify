import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/location_entity.dart';
import 'package:solatify/features/prayer_schedule/domain/repositories/location_repository.dart';
import 'package:solatify/features/prayer_schedule/domain/usecases/update_location.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/settings/data/datasources/settings_local_data_source.dart';
import 'package:solatify/features/settings/data/repositories/settings_repository_impl.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';
import 'package:solatify/features/settings/presentation/screens/settings_screen.dart';

const _berlin = LocationEntity(
  latitude: 52.52,
  longitude: 13.405,
  city: 'Berlin',
  country: 'Germany',
  timezoneName: 'Europe/Berlin',
);
const _istanbul = LocationEntity(
  latitude: 41.0082,
  longitude: 28.9784,
  city: 'Istanbul',
  country: 'Turkey',
  timezoneName: 'Europe/Istanbul',
);

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('diyanet_rule_setting');
    Hive.init(tempDir.path);
    await Hive.openBox<dynamic>(HiveService.settingsBoxName);
  });

  tearDown(() async {
    await Hive.close();
    tempDir.deleteSync(recursive: true);
  });

  Future<void> openRow(
    WidgetTester tester, {
    required LocationEntity place,
    required String method,
    required String shown,
  }) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          settingsProvider.overrideWith((ref) => _Settings(method)),
          locationProvider.overrideWith(
            (ref) =>
                LocationNotifier(_Place(place), UpdateLocation(_Place(place))),
          ),
        ],
        child: const MaterialApp(
          locale: Locale('id'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: SettingsScreen(),
        ),
      ),
    );
    final row = find.text('Aturan Lintang Tinggi');
    await tester.scrollUntilVisible(
      row,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    expect(find.text(shown), findsOneWidget);
    await tester.tap(row);
    await tester.pumpAndSettle();
  }

  testWidgets('with Diyanet in Berlin the setting names its own rule', (
    tester,
  ) async {
    await openRow(
      tester,
      place: _berlin,
      method: 'Turkey',
      shown: 'Aturan Diyanet sendiri',
    );
    expect(find.textContaining('tidak ada yang perlu dipilih'), findsOneWidget);
    expect(find.text('Sepertujuh malam'), findsNothing);

    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(find.textContaining('tidak ada yang perlu dipilih'), findsNothing);
    final settings = ProviderScope.containerOf(
      tester.element(find.byType(SettingsScreen)),
    ).read(settingsProvider);
    expect(settings.highLatitudeRule, 'middle');
    expect(settings.highLatitudeRuleChosen, isFalse);
  });

  testWidgets('elsewhere and with other methods it is still a choice', (
    tester,
  ) async {
    for (final (place, method) in [(_istanbul, 'Turkey'), (_berlin, 'MWL')]) {
      await openRow(
        tester,
        place: place,
        method: method,
        shown: 'Tengah malam',
      );
      expect(find.text('Sepertujuh malam'), findsOneWidget);
      expect(find.text('Aturan Diyanet sendiri'), findsNothing);
    }
  });
}

class _Settings extends SettingsNotifier {
  _Settings(String method)
    : super(
        const SettingsRepositoryImpl(
          localDataSource: SettingsLocalDataSourceImpl(),
        ),
      ) {
    state = state.copyWith(calculationMethod: method);
  }
}

class _Place implements LocationRepository {
  const _Place(this.place);

  final LocationEntity place;

  @override
  Future<LocationEntity> getCachedLocation() async => place;

  @override
  Future<LocationEntity?> getCurrentLocation() async => place;

  @override
  Future<void> cacheLocation(LocationEntity location) async {}

  @override
  Future<LocationEntity?> completeName(LocationEntity location) async => null;
}
