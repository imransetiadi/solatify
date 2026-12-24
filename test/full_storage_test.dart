import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:solatify/core/backup/backup_service.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/utils/full_storage.dart';

import 'support/full_phone.dart';

void main() {
  late Directory folder;
  late FullPhone phone;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('solatify_full_');
    phone = FullPhone();
    IOOverrides.global = phone;
    Hive.init(folder.path);
  });

  tearDown(() async {
    phone.isFull = false;
    await Hive.close();
    IOOverrides.global = null;
    folder.deleteSync(recursive: true);
  });

  test('knows a full phone from other faults', () {
    expect(
      isStorageFull(
        const FileSystemException('', '', OSError('No space left', 28)),
      ),
      isTrue,
    );
    expect(
      isStorageFull(
        const FileSystemException('', '', OSError('Permission denied', 13)),
      ),
      isFalse,
    );
    expect(isStorageFull(const FormatException()), isFalse);
  });

  group('restoring a backup on a full phone', () {
    const service = BackupService();

    test('keeps the records that are there', () async {
      final tracker = await Hive.openBox<dynamic>('prayer_tracker');
      await tracker.putAll({for (var day = 10; day < 30; day++) '$day': day});
      final backup = await service.export();
      await tracker.clear();
      await tracker.put('today', 'kept');
      final settings = await Hive.openBox<dynamic>('settings');
      await settings.put('calculation_method', 'Kemenag');

      phone.isFull = true;
      await expectLater(
        service.restore(backup),
        throwsA(predicate(isStorageFull)),
      );

      expect(tracker.toMap(), {'today': 'kept'});
      expect(settings.get('calculation_method'), 'Kemenag');

      // Also in the files.
      phone.isFull = false;
      await Hive.close();
      final reopened = await Hive.openBox<dynamic>('prayer_tracker');
      expect(reopened.toMap(), {'today': 'kept'});
    });

    test('writes the largest box first, so that nothing is mixed', () async {
      final settings = await Hive.openBox<dynamic>('settings');
      final tracker = await Hive.openBox<dynamic>('prayer_tracker');
      await settings.put('calculation_method', 'Turkey');
      await tracker.putAll({for (var day = 10; day < 30; day++) '$day': day});
      final backup = await service.export();
      await settings.put('calculation_method', 'Kemenag');

      final written = <String>[];
      settings.watch().listen((_) => written.add('settings'));
      tracker.watch().listen((_) => written.add('prayer_tracker'));
      await service.restore(backup);
      await pumpEventQueue();

      expect(written.first, 'prayer_tracker');
      expect(settings.get('calculation_method'), 'Turkey');
    });
  });

  group('a file that cannot be opened', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    setUp(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (_) async => folder.path,
          );
    });

    /// Hive also reports a failure to nobody in particular.
    Future<Box<dynamic>?> open(String name) {
      final box = Completer<Box<dynamic>?>();
      runZonedGuarded(
        () async => box.complete(await HiveService.openBoxOnDemand(name)),
        (_, _) {},
      );
      return box.future;
    }

    List<String> filesOfTracker() => [
      for (final file in folder.listSync())
        if (file.uri.pathSegments.last.startsWith('prayer_tracker.hive'))
          file.uri.pathSegments.last,
    ];

    test('is left alone when the phone is full', () async {
      final tracker = await Hive.openBox<dynamic>('prayer_tracker');
      await tracker.put('today', 'kept');
      // Closing deletes the lock file, and a new one needs room.
      await Hive.close();

      phone.isFull = true;
      expect(await open('prayer_tracker'), isNull);
      expect(filesOfTracker(), ['prayer_tracker.hive']);

      phone.isFull = false;
      final reopened = await open('prayer_tracker');
      expect(reopened!.get('today'), 'kept');
    });

    test('is moved aside, not deleted, when it is broken', () async {
      final tracker = await Hive.openBox<dynamic>('prayer_tracker');
      await tracker.put('today', 'kept');
      await Hive.close();
      final path = '${folder.path}/prayer_tracker.hive';
      final contents = File(path).readAsBytesSync();

      phone.broken = path;
      final fresh = await open('prayer_tracker');

      expect(fresh, isEmpty);
      final aside = filesOfTracker().singleWhere(
        (name) => name.startsWith('prayer_tracker.hive.corrupt-'),
      );
      expect(File('${folder.path}/$aside').readAsBytesSync(), contents);
    });
  });
}
