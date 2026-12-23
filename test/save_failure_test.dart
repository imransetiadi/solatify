import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/utils/full_storage.dart';
import 'package:solatify/core/widgets/save_failure_messages.dart';
import 'package:solatify/features/dhikr/presentation/providers/dhikr_tally_provider.dart';
import 'package:solatify/features/notifications/data/services/notification_service.dart';
import 'package:solatify/features/prayer_schedule/data/bundled_towns.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/location_entity.dart';
import 'package:solatify/features/prayer_schedule/domain/repositories/location_repository.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/town_search_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/manual_location_dialog.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/settings/domain/entities/extra_reminder.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

import 'support/full_phone.dart';

const _full = FileSystemException(
  'writeFrom failed',
  'settings.hive',
  OSError('No space left on device', 28),
);

/// What the app does when a change cannot be saved.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('on a phone that is full', () {
    late Directory folder;
    late FullPhone phone;
    late ProviderContainer container;
    late List<Object> failures;

    setUp(() async {
      folder = await Directory.systemTemp.createTemp('solatify_save_failure_');
      phone = FullPhone();
      IOOverrides.global = phone;
      Hive.init(folder.path);
      for (final box in ['settings', 'location_cache', 'quran_bookmarks']) {
        await Hive.openBox<dynamic>(box);
      }
      container = ProviderContainer();
      failures = [];
      final reports = HiveService.saveFailures.listen(failures.add);
      addTearDown(reports.cancel);
      phone.isFull = true;
    });

    tearDown(() async {
      container.dispose();
      phone.isFull = false;
      await Hive.close();
      IOOverrides.global = null;
      folder.deleteSync(recursive: true);
    });

    test('a setting stays as it was, and the user is told', () async {
      final settings = container.read(settingsProvider.notifier);
      final before = container.read(settingsProvider);
      await expectLater(
        settings.updateCalculationMethod('Turkey'),
        throwsA(predicate(isStorageFull)),
      );
      await expectLater(
        settings.setExtraReminder(ExtraReminder.morningDhikr, true),
        throwsA(predicate(isStorageFull)),
      );
      await pumpEventQueue();

      final after = container.read(settingsProvider);
      expect(after.calculationMethod, before.calculationMethod);
      expect(after.extraReminders, before.extraReminders);
      expect(failures, hasLength(2));
    });

    test('a verse is not starred and not the last one read', () async {
      final bookmarks = container.read(quranBookmarksProvider.notifier);
      await bookmarks.toggleBookmark(18, 10);
      await bookmarks.setLastRead(18, 10, 'Al-Kahf');
      await pumpEventQueue();

      final state = container.read(quranBookmarksProvider);
      expect(state.bookmarkedKeys, isEmpty);
      expect(state.lastReadSurah, isNull);
      expect(failures, hasLength(2));
    });

    test('dhikr goes on counting, which is said once', () async {
      final tally = container.read(dhikrTallyProvider.notifier);
      for (var i = 0; i < 3; i++) {
        tally.add();
        await pumpEventQueue();
      }
      expect(container.read(dhikrTallyProvider).count, 3);
      expect(failures, hasLength(1));
    });

    test('what the app notes down for itself fails quietly', () async {
      await NotificationService().recordScheduleSuccess(
        scheduledCount: 148,
        permissionStatus: 'ready',
      );
      await pumpEventQueue();
      expect(failures, isEmpty);
    });
  });

  testWidgets('a city that was not saved is not said to be the new one', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        townSearchProvider.overrideWith((ref) => BundledTowns.fallback),
        locationRepositoryProvider.overrideWithValue(const _FullRepository()),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: _app(
          Consumer(
            builder: (context, _, _) => TextButton(
              onPressed: () => showManualLocationDialog(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Medan');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Medan').last);
    await tester.pumpAndSettle();

    expect(container.read(locationProvider).city, 'Surabaya');
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.textContaining('Lokasi diubah'), findsNothing);
    expect(find.textContaining('Ruang di HP sudah penuh'), findsOneWidget);
  });

  for (final (language, full, other) in [
    ('id', 'Ruang di HP sudah penuh', 'Perubahan gagal disimpan'),
    ('en', 'Your phone is out of storage', 'Could not save the change'),
  ]) {
    testWidgets('says why, in place of "done", $language', (tester) async {
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text('done'))),
              child: const Text('change'),
            ),
          ),
          language: language,
        ),
      );
      await tester.tap(find.text('change'));
      await tester.pump();
      HiveService.reportSaveFailure(_full);
      await tester.pumpAndSettle();
      expect(find.text('done'), findsNothing);
      expect(find.textContaining(full), findsOneWidget);

      HiveService.reportSaveFailure(StateError('box is closed'));
      await tester.pumpAndSettle();
      expect(find.textContaining(full), findsNothing);
      expect(find.textContaining(other), findsOneWidget);
    });
  }

  test('the room is tried by writing', () async {
    final folder = Directory.systemTemp.createTempSync('solatify_room_');
    addTearDown(() => folder.deleteSync(recursive: true));
    final phone = FullPhone();
    IOOverrides.global = phone;
    addTearDown(() => IOOverrides.global = null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => folder.path,
        );
    expect(await hasRoomFor(1000), isTrue);
    phone.isFull = true;
    expect(await hasRoomFor(1000), isFalse);
    expect(folder.listSync(), isEmpty);
  });
}

Widget _app(Widget page, {String language = 'id'}) => MaterialApp(
  locale: Locale(language),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  builder: (_, child) => SaveFailureMessages(child: child!),
  home: Scaffold(body: page),
);

class _FullRepository implements LocationRepository {
  const _FullRepository();

  @override
  Future<LocationEntity> getCachedLocation() async => const LocationEntity(
    latitude: -7.2575,
    longitude: 112.7521,
    city: 'Surabaya',
    country: 'Indonesia',
  );

  @override
  Future<void> cacheLocation(LocationEntity location) async => throw _full;

  @override
  Future<LocationEntity?> completeName(LocationEntity location) async => null;

  @override
  Future<LocationEntity?> getCurrentLocation() async => null;
}
