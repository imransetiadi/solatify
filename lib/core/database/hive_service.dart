import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:solatify/core/database/hive_constants.dart';
import 'package:solatify/core/utils/full_storage.dart';

class HiveService {
  static const String settingsBoxName = HiveConstants.settingsBox;
  static const String trackerBoxName = HiveConstants.trackerBox;
  static const String locationBoxName = HiveConstants.locationBox;
  static const String quranDetailBoxName = HiveConstants.quranDetailBox;
  static const String quranBookmarksBoxName = HiveConstants.quranBookmarksBox;

  static bool _hiveInitialized = false;
  static const String _adhanNotificationsEnabledKey =
      'adhan_notifications_enabled';
  static const String _manualAdhanNotificationDefaultMigratedKey =
      'adhan_notifications_manual_default_migrated';

  /// Boxes opened at startup. The Quran surah-detail cache is left out on
  /// purpose: Hive reads a whole box into memory when it opens, and that
  /// cache grows with every surah read, so it is opened on first use via
  /// [openBoxOnDemand] instead of delaying every cold start.
  static final List<String> _allBoxNames = [
    settingsBoxName,
    trackerBoxName,
    locationBoxName,
    quranBookmarksBoxName,
  ];

  /// Opens [name] if needed (with the same recovery as startup boxes) and
  /// returns it, or null if it cannot be opened.
  static Future<Box<dynamic>?> openBoxOnDemand(String name) async {
    if (!_hiveInitialized && !Hive.isBoxOpen(name)) {
      await ensureBoxesOpen();
    }
    await _openBoxSafe(name);
    return tryGetBox(name);
  }

  static Future<void> ensureBoxesOpen() async {
    try {
      // Ensure Hive itself is initialized first
      if (!_hiveInitialized) {
        await Hive.initFlutter();
        _hiveInitialized = true;
      }

      for (final name in _allBoxNames) {
        await _openBoxSafe(name);
      }
      await ensureManualAdhanNotificationDefault();
    } catch (e) {
      debugPrint('Error ensuring boxes are open: $e');
    }
  }

  static Future<void> init() async {
    if (!_hiveInitialized) {
      await Hive.initFlutter();
      _hiveInitialized = true;
    }

    for (final name in _allBoxNames) {
      await _openBoxSafe(name);
    }
    await ensureManualAdhanNotificationDefault();
  }

  static Future<void> ensureManualAdhanNotificationDefault() async {
    final box = _tryGetBox(settingsBoxName);
    if (box == null) return;

    final migrated = box.get(
      _manualAdhanNotificationDefaultMigratedKey,
      defaultValue: false,
    );
    if (migrated == true) return;

    await box.put(_adhanNotificationsEnabledKey, false);
    await box.put(_manualAdhanNotificationDefaultMigratedKey, true);
  }

  /// Boxes holding data the user created; their files are never deleted. The
  /// other boxes are caches that can be rebuilt.
  static const Set<String> _userDataBoxNames = {
    settingsBoxName,
    trackerBoxName,
    locationBoxName,
    quranBookmarksBoxName,
  };

  /// Opens a box safely.
  ///
  /// Hive already repairs truncated writes on its own, so an error here is
  /// often transient (e.g. a file lock right after resume). It is retried
  /// once before recovery. Recovery recreates the box so the app keeps
  /// working; for user-data boxes the old file is first moved aside as
  /// `.corrupt-<timestamp>` instead of being deleted. On a phone that is full
  /// nothing is wrong with the file, so it is left for the next start.
  static Future<void> _openBoxSafe(String name) async {
    if (Hive.isBoxOpen(name)) return;

    try {
      await Hive.openBox<dynamic>(name);
      return;
    } catch (e) {
      debugPrint('Error opening box "$name": $e. Retrying once...');
    }

    await Future<void>.delayed(const Duration(milliseconds: 300));
    try {
      await Hive.openBox<dynamic>(name);
      return;
    } catch (e) {
      debugPrint('Box "$name" still cannot be opened: $e');
      if (isStorageFull(e)) return;
    }

    try {
      if (_userDataBoxNames.contains(name)) {
        await _moveBoxFileAside(name);
      }
      await Hive.deleteBoxFromDisk(name);
      await Hive.openBox<dynamic>(name);
      debugPrint('Box "$name" recreated after recovery.');
    } catch (e) {
      debugPrint('Failed to recover box "$name": $e');
    }
  }

  /// Renames the file, which works without any room left, unlike a copy.
  static Future<void> _moveBoxFileAside(String name) async {
    final directory = await getApplicationDocumentsDirectory();
    final file = File('${directory.path}/$name.hive');
    if (!await file.exists()) return;
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final kept = await file.rename('${file.path}.corrupt-$stamp');
    debugPrint('Moved unreadable box "$name" to ${kept.path}');
  }

  /// Safe version of getBox that returns null if the box is not open.
  static Box<dynamic>? tryGetBox(String name) {
    if (!Hive.isBoxOpen(name)) return null;
    try {
      return Hive.box<dynamic>(name);
    } catch (e) {
      debugPrint('Error accessing box "$name": $e');
      return null;
    }
  }

  // Keep internal reference for backward compat
  static Box<dynamic>? _tryGetBox(String name) => tryGetBox(name);

  static final _saveFailures = StreamController<Object>.broadcast();

  /// Why something that the user changed could not be saved, for the app to
  /// tell them.
  static Stream<Object> get saveFailures => _saveFailures.stream;

  static void reportSaveFailure(Object error) => _saveFailures.add(error);

  // Settings helpers

  /// Saves what the user changed. A failure is reported to them.
  static Future<void> saveSetting(String key, dynamic value) async {
    try {
      await _putSetting(key, value);
    } catch (error) {
      reportSaveFailure(error);
      rethrow;
    }
  }

  /// Saves what the app notes down for itself, and goes on without it when that
  /// fails.
  static Future<void> noteSetting(String key, dynamic value) async {
    try {
      await _putSetting(key, value);
    } catch (error) {
      debugPrint('Could not note down "$key": $error');
    }
  }

  static Future<void> _putSetting(String key, dynamic value) async {
    final box = _tryGetBox(settingsBoxName);
    if (box == null) return;

    await box.put(key, value);
  }

  static dynamic getSetting(String key, {dynamic defaultValue}) {
    final box = _tryGetBox(settingsBoxName);
    if (box == null) return defaultValue;

    return box.get(key, defaultValue: defaultValue);
  }

  // Location helpers
  static Future<void> cacheLocation(Map<String, dynamic> locationData) async {
    final box = _tryGetBox(locationBoxName);
    if (box == null) return;

    await box.put('current', locationData);
  }

  static Map<String, dynamic>? getCachedLocation() {
    final box = _tryGetBox(locationBoxName);
    if (box == null) return null;

    final data = box.get('current');
    if (data == null) return null;
    return Map<String, dynamic>.from(data);
  }

  // Prayer time offsets helpers
  static Future<void> savePrayerOffsets(Map<String, int> offsets) async {
    await saveSetting('prayer_offsets', offsets);
  }

  static Map<String, int> getPrayerOffsets() {
    final data = getSetting('prayer_offsets', defaultValue: <String, int>{});

    final result = {
      'subuh': 0,
      'dzuhur': 0,
      'ashar': 0,
      'magrib': 0,
      'isya': 0,
    };

    if (data is Map) {
      for (final key in result.keys) {
        if (data.containsKey(key)) {
          final val = data[key];
          if (val is int) {
            result[key] = val;
          } else if (val is num) {
            result[key] = val.toInt();
          }
        }
      }
    }
    return result;
  }
}
