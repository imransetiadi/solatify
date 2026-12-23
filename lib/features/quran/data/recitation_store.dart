import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';

/// What is on the phone of the recitation of one surah.
typedef KeptFiles = ({int verses, int bytes, bool isComplete});

/// Recitations kept on the phone, one file for each verse. The terms of
/// alquran.cloud allow downloading recitations for personal use and ask apps to
/// keep them.
///
/// A surah is downloaded into the folder "2.part", which is called "2" once all
/// of its verses are there. So a download that was interrupted goes on where it
/// stopped.
class RecitationStore {
  RecitationStore({
    Future<Directory> Function()? parentFolder,
    http.Client Function()? newClient,
    this.pauseBeforeRetry = const Duration(seconds: 2),
  }) : _parentFolder = parentFolder ?? _defaultFolder,
       _newClient = newClient ?? http.Client.new;

  final Future<Directory> Function() _parentFolder;
  final http.Client Function() _newClient;
  final Duration pauseBeforeRetry;

  static const int _atOnce = 3;
  static const int _attempts = 3;
  static const Duration _patience = Duration(seconds: 30);

  /// On Android left out of the backup, see res/xml/backup_rules.xml: with
  /// more than 25 MB in it Android makes no backup of the app at all. On
  /// iPhone in the folder that iCloud leaves out; iOS may empty it when space
  /// runs out, and the verses are then streamed again.
  static Future<Directory> _defaultFolder() =>
      defaultTargetPlatform == TargetPlatform.iOS
      ? getApplicationCacheDirectory()
      : getApplicationSupportDirectory();

  late final Future<String> _root = _parentFolder().then(
    (parent) => '${parent.path}/recitations/ar.alafasy',
  );

  /// By surah number.
  Future<Map<int, KeptFiles>> all() async {
    final root = Directory(await _root);
    if (!await root.exists()) return const {};
    final kept = <int, KeptFiles>{};
    await for (final entry in root.list()) {
      if (entry is! Directory) continue;
      final name = entry.uri.pathSegments.lastWhere((part) => part.isNotEmpty);
      final surah = int.tryParse(name.replaceFirst(_part, ''));
      if (surah == null) continue;
      final isComplete = !name.endsWith(_part);
      if (!isComplete && kept.containsKey(surah)) continue;
      var verses = 0;
      var bytes = 0;
      await for (final file in entry.list()) {
        if (file is! File || !file.path.endsWith('.mp3')) continue;
        verses++;
        bytes += await file.length();
      }
      kept[surah] = (verses: verses, bytes: bytes, isComplete: isComplete);
    }
    return kept;
  }

  /// Gives the file of a verse of [surah], or null when it has to be streamed.
  Future<Uri? Function(int verse)> filesOf(int surah) async {
    final folder = '${await _root}/$surah';
    return (verse) {
      for (final path in ['$folder/$verse.mp3', '$folder$_part/$verse.mp3']) {
        if (File(path).existsSync()) return Uri.file(path);
      }
      return null;
    };
  }

  /// Downloads the verses of [surah] that are missing. [firstAyah] is the
  /// number of its first verse in the whole Qur'an. Calls [onProgress] with the
  /// number of verses that are there. Ends early, without an error, when
  /// [stopped] completes.
  ///
  /// Throws a [FileSystemException] when the phone cannot store more, and
  /// another exception when the connection fails.
  Future<void> download(
    int surah, {
    required int firstAyah,
    required int verses,
    required void Function(int verses) onProgress,
    required Future<void> stopped,
  }) async {
    final folder = Directory('${await _root}/$surah');
    if (await folder.exists()) return;
    final part = Directory('${folder.path}$_part');
    await part.create(recursive: true);
    Future<List<int>> missingVerses() async => [
      for (var verse = 1; verse <= verses; verse++)
        if (!await File('${part.path}/$verse.mp3').exists()) verse,
    ];

    final missing = Queue.of(await missingVerses());
    var there = verses - missing.length;
    onProgress(there);

    final client = _newClient();
    var isOver = false;
    unawaited(
      stopped.then((_) {
        isOver = true;
        client.close();
      }),
    );
    (Object, StackTrace)? failure;
    Future<void> work() async {
      while (!isOver && missing.isNotEmpty) {
        final verse = missing.removeFirst();
        try {
          await _fetch(
            client,
            Verse.recitationUrl(firstAyah + verse - 1),
            '${part.path}/$verse.mp3',
            isOver: () => isOver,
          );
          if (!isOver) onProgress(++there);
        } catch (error, stack) {
          if (!isOver) failure = (error, stack);
          isOver = true;
        }
      }
    }

    try {
      await Future.wait([for (var i = 0; i < _atOnce; i++) work()]);
    } finally {
      client.close();
    }
    if (failure case (final error, final stack)?) {
      Error.throwWithStackTrace(error, stack);
    }
    if (!isOver && (await missingVerses()).isEmpty) {
      await part.rename(folder.path);
    }
  }

  Future<void> _fetch(
    http.Client client,
    String url,
    String path, {
    required bool Function() isOver,
  }) async {
    for (var attempt = 1; ; attempt++) {
      try {
        final response = await client
            .send(http.Request('GET', Uri.parse(url)))
            .timeout(_patience);
        // The sign-in page of a hotel's Wi-Fi also answers with 200.
        final type = response.headers['content-type'] ?? '';
        if (response.statusCode != 200 || !type.startsWith('audio/')) {
          throw http.ClientException(
            'No recitation: ${response.statusCode} $type',
          );
        }
        final file = File('$path.tmp');
        await response.stream.timeout(_patience).pipe(file.openWrite());
        final expected = response.contentLength;
        if (expected != null && expected != await file.length()) {
          throw http.ClientException('The recitation is cut off');
        }
        await file.rename(path);
        return;
      } on FileSystemException {
        rethrow;
      } catch (_) {
        if (attempt == _attempts || isOver()) rethrow;
        await Future<void>.delayed(pauseBeforeRetry * attempt);
      }
    }
  }

  Future<void> delete(int surah) async {
    for (final name in ['$surah', '$surah$_part']) {
      final folder = Directory('${await _root}/$name');
      if (await folder.exists()) await folder.delete(recursive: true);
    }
  }

  static const _part = '.part';
}
