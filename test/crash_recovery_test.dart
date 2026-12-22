import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('crash_recovery_test_dir');
    Hive.init(tempDir.path);
    await initializeDateFormatting('id_ID', null);
    await Hive.openBox<dynamic>(HiveService.settingsBoxName);
    await Hive.openBox<dynamic>(HiveService.trackerBoxName);
    await Hive.openBox<dynamic>(HiveService.locationBoxName);
    await Hive.openBox<dynamic>(HiveService.quranIndexBoxName);
    await Hive.openBox<dynamic>(HiveService.quranDetailBoxName);
    await Hive.openBox<dynamic>(HiveService.quranBookmarksBoxName);
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  test('Tracker provider survives corrupt entries', () {
    final box = Hive.box<dynamic>(HiveService.quranBookmarksBoxName);
    box.put('last_read', 'unexpected-string');
    box.put('list', 'unexpected-string');

    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(() => container.read(quranBookmarksProvider), returnsNormally);
    final state = container.read(quranBookmarksProvider);
    expect(state.bookmarkedKeys, isEmpty);
  });

  test('Settings provider returns safe defaults on corrupt data', () {
    final box = Hive.box<dynamic>(HiveService.settingsBoxName);
    box.put('prayer_offsets', 'not-a-map');

    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(() => container.read(settingsProvider), returnsNormally);
    final state = container.read(settingsProvider);
    expect(state.calculationMethod, 'Kemenag');
    expect(state.prayerOffsets.length, 5);
  });
}
