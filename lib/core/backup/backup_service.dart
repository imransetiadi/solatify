import 'dart:convert';

import 'package:hive/hive.dart';
import 'package:solatify/core/database/hive_constants.dart';

/// Why a backup file could not be restored.
enum BackupError { notJson, notSolatify, newerVersion }

class BackupException implements Exception {
  const BackupException(this.error);
  final BackupError error;

  @override
  String toString() => 'BackupException(${error.name})';
}

/// Copies the user's own data (settings, prayer tracker, saved location,
/// Qur'an bookmarks) to and from a JSON document, so it survives a new
/// phone or a reinstall. Caches are left out: they rebuild themselves.
class BackupService {
  const BackupService();

  static const String appTag = 'solatify';
  static const int formatVersion = 1;

  static const List<String> boxNames = [
    HiveConstants.settingsBox,
    HiveConstants.trackerBox,
    HiveConstants.locationBox,
    HiveConstants.quranBookmarksBox,
  ];

  /// Settings key holding when the user last shared a backup (UTC ISO).
  static const String lastBackupKey = 'last_backup_at';

  /// Settings key holding when the user put the reminder off (UTC ISO).
  static const String reminderPutOffKey = 'backup_reminder_put_off_at';

  /// After this long without a backup, the app asks for one, and after this
  /// long again when the user put it off.
  static const Duration staleAfter = Duration(days: 30);

  /// When the user last shared a backup, or null if never.
  Future<DateTime?> lastBackupAt() => _date(lastBackupKey);

  Future<void> recordBackup({DateTime? now}) => _setDate(lastBackupKey, now);

  /// When the user last put the reminder off, or null if never.
  Future<DateTime?> reminderPutOffAt() => _date(reminderPutOffKey);

  Future<void> putReminderOff({DateTime? now}) =>
      _setDate(reminderPutOffKey, now);

  Future<DateTime?> _date(String key) async {
    final value = (await _open(HiveConstants.settingsBox)).get(key);
    return value is String ? DateTime.tryParse(value)?.toLocal() : null;
  }

  Future<void> _setDate(String key, DateTime? now) async {
    await (await _open(
      HiveConstants.settingsBox,
    )).put(key, (now ?? DateTime.now()).toUtc().toIso8601String());
  }

  /// Whether to nudge for a backup: never made, or older than [staleAfter].
  static bool isStale(DateTime? lastBackup, DateTime now) =>
      lastBackup == null || now.difference(lastBackup) > staleAfter;

  Future<Box<dynamic>> _open(String name) async =>
      Hive.isBoxOpen(name) ? Hive.box<dynamic>(name) : Hive.openBox(name);

  /// Bytes enough to save or restore a backup of some years.
  static const int roomNeeded = 2 * 1024 * 1024;

  /// The backup as pretty-printed JSON. Entries that are not plain JSON
  /// data are skipped rather than failing the whole backup.
  Future<String> export({DateTime? now}) async {
    final boxes = <String, Map<String, dynamic>>{};
    for (final name in boxNames) {
      final box = await _open(name);
      final entries = <String, dynamic>{};
      for (final key in box.keys) {
        if (HiveConstants.phoneKeys.contains(key)) continue;
        final value = _toJson(box.get(key));
        if (value != _skip) entries[key.toString()] = value;
      }
      boxes[name] = entries;
    }
    return const JsonEncoder.withIndent('  ').convert({
      'app': appTag,
      'version': formatVersion,
      'createdAt': (now ?? DateTime.now()).toUtc().toIso8601String(),
      'boxes': boxes,
    });
  }

  /// Replaces the data in each box the backup contains. Boxes the backup
  /// does not mention are left alone. Returns how many entries were
  /// restored. Throws [BackupException] before touching anything when the
  /// document is not a Solatify backup this version can read.
  Future<int> restore(String json) async {
    final Object? decoded;
    try {
      decoded = jsonDecode(json);
    } on FormatException {
      throw const BackupException(BackupError.notJson);
    }
    if (decoded is! Map || decoded['app'] != appTag) {
      throw const BackupException(BackupError.notSolatify);
    }
    final version = decoded['version'];
    if (version is! int || version > formatVersion) {
      throw const BackupException(BackupError.newerVersion);
    }
    final boxes = decoded['boxes'];
    if (boxes is! Map) throw const BackupException(BackupError.notSolatify);

    final contents = [
      for (final name in boxNames)
        if (boxes[name] case final Map<dynamic, dynamic> entries)
          (
            name: name,
            entries: {
              for (final MapEntry(:key, :value) in entries.entries)
                // Older versions put them in the file.
                if (!HiveConstants.phoneKeys.contains(key)) key: value,
            },
          ),
    ];
    // The largest first: on a phone that is full it is the one that fails, and
    // nothing has been changed by then.
    contents.sort((a, b) => b.entries.length.compareTo(a.entries.length));
    var restored = 0;
    for (final (:name, :entries) in contents) {
      final box = await _open(name);
      // Emptying the box first would lose what it holds when the entries of the
      // backup cannot be written.
      await box.putAll(entries);
      await box.deleteAll([
        for (final key in box.keys)
          if (!entries.containsKey(key) &&
              !HiveConstants.phoneKeys.contains(key))
            key,
      ]);
      restored += entries.length;
    }
    // The file was made before its own date was noted, so without this the app
    // would say that there never was a backup.
    final createdAt = DateTime.tryParse('${decoded['createdAt']}');
    if (createdAt != null) await recordBackup(now: createdAt);
    return restored;
  }

  static const Object _skip = Object();

  static Object? _toJson(Object? value) {
    if (value == null || value is bool || value is num || value is String) {
      return value;
    }
    if (value is List) {
      final out = <Object?>[];
      for (final item in value) {
        final converted = _toJson(item);
        if (converted == _skip) return _skip;
        out.add(converted);
      }
      return out;
    }
    if (value is Map) {
      final out = <String, Object?>{};
      for (final entry in value.entries) {
        final converted = _toJson(entry.value);
        if (converted == _skip) return _skip;
        out[entry.key.toString()] = converted;
      }
      return out;
    }
    return _skip;
  }
}
