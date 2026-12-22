import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/features/settings/data/datasources/settings_local_data_source.dart';

void main() {
  const source = SettingsLocalDataSourceImpl();
  late Directory tempDir;
  late Box<dynamic> box;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('theme_default_test');
    Hive.init(tempDir.path);
    box = await Hive.openBox<dynamic>(HiveService.settingsBoxName);
  });

  tearDown(() async {
    await Hive.close();
    tempDir.deleteSync(recursive: true);
  });

  test('without a choice the app follows the phone', () async {
    expect(source.getSettings().themeMode, ThemeMode.system);
    // Also after the other settings are in use.
    await box.put('onboarding_completed', true);
    expect(source.getSettings().themeMode, ThemeMode.system);
  });

  for (final mode in ThemeMode.values) {
    test('the choice ${mode.name} is kept', () async {
      await source.updateThemeMode(mode);
      expect(source.getSettings().themeMode, mode);
    });
  }
}
