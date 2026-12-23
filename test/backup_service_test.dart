import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:solatify/core/backup/backup_service.dart';

void main() {
  late Directory tempDir;
  const service = BackupService();

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('solatify_backup_');
    Hive.init(tempDir.path);
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  test('a backup restores settings, tracker, location and bookmarks', () async {
    final settings = await Hive.openBox<dynamic>('settings');
    await settings.put('calculation_method', 'Turkey');
    await settings.put('prayer_offsets', {'subuh': 2});
    final tracker = await Hive.openBox<dynamic>('prayer_tracker');
    await tracker.put('2026-12-19', {
      'date': '2026-12-19',
      'prayers': {'subuh': 'onTime'},
      'habits': ['Baca Al-Kahfi'],
    });
    final location = await Hive.openBox<dynamic>('location_cache');
    await location.put('current', {'city': 'Istanbul', 'latitude': 41.0});
    final bookmarks = await Hive.openBox<dynamic>('quran_bookmarks');
    await bookmarks.put('list', ['18:10']);

    final json = await service.export(now: DateTime.utc(2026, 12, 20));
    final decoded = jsonDecode(json) as Map<String, dynamic>;
    expect(decoded['app'], 'solatify');
    expect(decoded['createdAt'], '2026-12-20T00:00:00.000Z');

    // Data changes or is lost (new phone), then the backup comes back.
    await settings.put('calculation_method', 'Kemenag');
    await settings.put('stale_key', true);
    await tracker.clear();

    final restored = await service.restore(json);
    expect(restored, 5);
    expect(settings.get('calculation_method'), 'Turkey');
    expect(settings.get('stale_key'), isNull);
    expect(Map<String, dynamic>.from(settings.get('prayer_offsets') as Map), {
      'subuh': 2,
    });
    final day = Map<String, dynamic>.from(tracker.get('2026-12-19') as Map);
    expect(day['habits'], ['Baca Al-Kahfi']);
    expect((location.get('current') as Map)['city'], 'Istanbul');
    expect(bookmarks.get('list'), ['18:10']);
  });

  test('values that are not plain data are left out of the backup', () async {
    final settings = await Hive.openBox<dynamic>('settings');
    await settings.put('language', 'en');
    await settings.put('when', DateTime(2026));

    final boxes = (jsonDecode(await service.export()) as Map)['boxes'] as Map;
    expect(boxes['settings'], {'language': 'en'});
  });

  test(
    'files that are not a readable Solatify backup change nothing',
    () async {
      final settings = await Hive.openBox<dynamic>('settings');
      await settings.put('calculation_method', 'MWL');

      Future<BackupError> errorOf(String text) async {
        try {
          await service.restore(text);
        } on BackupException catch (e) {
          return e.error;
        }
        fail('expected a BackupException');
      }

      expect(await errorOf('not json'), BackupError.notJson);
      expect(await errorOf('{"app":"other"}'), BackupError.notSolatify);
      expect(
        await errorOf('{"app":"solatify","version":99,"boxes":{}}'),
        BackupError.newerVersion,
      );
      expect(settings.get('calculation_method'), 'MWL');
    },
  );

  test('remembers when the user last backed up', () async {
    await Hive.openBox<dynamic>('settings');
    expect(await service.lastBackupAt(), isNull);
    expect(BackupService.isStale(null, DateTime(2026, 12, 20)), isTrue);

    await service.recordBackup(now: DateTime.utc(2026, 12, 1));
    final last = await service.lastBackupAt();
    expect(last!.toUtc(), DateTime.utc(2026, 12, 1));
    expect(BackupService.isStale(last, DateTime.utc(2026, 12, 20)), isFalse);
    expect(BackupService.isStale(last, DateTime.utc(2027, 1, 5)), isTrue);
  });

  test('after a restore the date is that of the file', () async {
    final settings = await Hive.openBox<dynamic>('settings');
    await settings.put(
      BackupService.lastBackupKey,
      DateTime.utc(2026, 10).toIso8601String(),
    );
    final json = await service.export(now: DateTime.utc(2026, 12, 20));
    await settings.clear();
    await service.restore(json);
    expect((await service.lastBackupAt())!.toUtc(), DateTime.utc(2026, 12, 20));

    // A file without a readable date says nothing about it.
    await settings.clear();
    await service.restore(
      jsonEncode({
        'app': 'solatify',
        'version': 1,
        'createdAt': 'yesterday',
        'boxes': {'settings': <String, dynamic>{}},
      }),
    );
    expect(await service.lastBackupAt(), isNull);
  });
}
