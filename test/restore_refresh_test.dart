import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:solatify/core/backup/backup_service.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';
import 'package:solatify/features/settings/presentation/widgets/backup_section.dart';
import 'package:solatify/features/tracker/presentation/providers/tracker_provider.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('restore_refresh_');
    Hive.init(tempDir.path);
    for (final name in BackupService.boxNames) {
      await Hive.openBox<dynamic>(name);
    }
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  test('restored data shows without reopening the app', () async {
    // The backup comes from another phone.
    await Hive.box<dynamic>(HiveService.settingsBoxName).put('language', 'en');
    await Hive.box<dynamic>(
      HiveService.settingsBoxName,
    ).put('tracker_custom_habits', ['Baca Al-Kahfi']);
    await Hive.box<dynamic>(
      HiveService.quranBookmarksBoxName,
    ).put('list', ['18:10']);
    final backup = await const BackupService().export();
    for (final name in BackupService.boxNames) {
      await Hive.box<dynamic>(name).clear();
    }

    await Hive.box<dynamic>(HiveService.settingsBoxName).put('language', 'id');

    final container = ProviderContainer();
    addTearDown(container.dispose);
    // This phone has loaded its own (empty) data.
    expect(container.read(settingsProvider).language, 'id');
    expect(container.read(quranBookmarksProvider).bookmarkedKeys, isEmpty);
    expect(container.read(customHabitProvider), isEmpty);

    await const BackupService().restore(backup);
    refreshRestoredData(container.invalidate);
    // Settings load asynchronously.
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(container.read(settingsProvider).language, 'en');
    expect(container.read(quranBookmarksProvider).bookmarkedKeys, {'18:10'});
    expect(container.read(customHabitProvider), ['Baca Al-Kahfi']);
  });
}
