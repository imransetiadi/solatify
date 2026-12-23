import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:solatify/features/quran/domain/basmalah.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';

/// What is on the phone of the recitation of one surah.
typedef KeptFiles = ({int verses, int bytes, bool isComplete});

/// Recitations kept on the phone, one file for each verse. The terms of
/// alquran.cloud allow downloading recitations for personal use and ask apps to
/// keep them.
///
/// A surah is downloaded into the folder "2.part", which is called "2" once all
/// of its verses are there. So a download that was interrupted goes on where it
/// stopped. A phone that goes out can leave empty files behind; they count as
/// missing. The basmalah before verse 1 lies beside the folders, once for all.
class RecitationStore {
  RecitationStore({
    Future<Directory> Function()? parentFolder,
    Future<Directory> Function()? temporaryFolder,
    http.Client Function()? newClient,
    this.pauseBeforeRetry = const Duration(seconds: 2),
  }) : _parentFolder = parentFolder ?? _defaultFolder,
       _temporaryFolder = temporaryFolder ?? getTemporaryDirectory,
       _newClient = newClient ?? http.Client.new;

  final Future<Directory> Function() _parentFolder;
  final Future<Directory> Function() _temporaryFolder;
  final http.Client Function() _newClient;
  final Duration pauseBeforeRetry;

  /// Stands for the basmalah in the place of a verse number.
  static const int basmalah = 0;

  static const int _atOnce = 3;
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

  /// The verses of [fetchForRepeating].
  late final Future<String> _repeated = _temporaryFolder().then(
    (parent) => '${parent.path}/repeated/ar.alafasy',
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
      var isComplete = !name.endsWith(_part);
      if (!isComplete && kept.containsKey(surah)) continue;
      var verses = 0;
      var bytes = 0;
      var hasEmptyFile = false;
      await for (final file in entry.list()) {
        if (file is! File || !file.path.endsWith('.mp3')) continue;
        final size = await file.length();
        if (size == 0) {
          hasEmptyFile = true;
          continue;
        }
        verses++;
        bytes += size;
      }
      if (isComplete && hasEmptyFile) {
        isComplete = false;
        await _reopen(entry);
      }
      kept[surah] = (verses: verses, bytes: bytes, isComplete: isComplete);
    }
    return kept;
  }

  /// Lets [download] fetch what is missing in the folder of a whole surah.
  Future<void> _reopen(Directory folder) async {
    final part = Directory('${folder.path}$_part');
    if (await part.exists()) await part.delete(recursive: true);
    await folder.rename(part.path);
  }

  static bool _isThere(String path) => File(path).statSync().size > 0;

  /// Gives the file of a verse of [surah] or of its [basmalah], or null when it
  /// has to be streamed.
  Future<Uri? Function(int verse)> filesOf(int surah) async {
    final root = await _root;
    final folder = '$root/$surah';
    final repeated = '${await _repeated}/$surah';
    return (verse) {
      for (final path in [
        if (verse == basmalah) ...['$root/$basmalah.mp3', '$root/1/1.mp3'],
        '$folder/$verse.mp3',
        '$folder$_part/$verse.mp3',
        '$repeated/$verse.mp3',
      ]) {
        if (_isThere(path)) return Uri.file(path);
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
    List<int> missingVerses() => [
      for (var verse = 1; verse <= verses; verse++)
        if (!_isThere('${part.path}/$verse.mp3')) verse,
    ];

    final missing = Queue.of(missingVerses());
    var there = verses - missing.length;
    onProgress(there);

    final isDone = await _fetchAll(
      missing,
      part,
      urlOf: (verse) => Verse.recitationUrl(firstAyah + verse - 1),
      onFetched: () => onProgress(++there),
      stopped: stopped,
    );
    if (!isDone || missingVerses().isNotEmpty) return;
    if (opensWithBasmalah(surah) && !await keepBasmalah(stopped: stopped)) {
      return;
    }
    await part.rename(folder.path);
  }

  /// Downloads the basmalah unless it is there. Returns false when [stopped]
  /// completed first.
  Future<bool> keepBasmalah({required Future<void> stopped}) async {
    final root = Directory(await _root);
    if (_isThere('${root.path}/$basmalah.mp3')) return true;
    await root.create(recursive: true);
    return _fetchAll(
      Queue.of([basmalah]),
      root,
      urlOf: (_) => Verse.recitationUrl(1),
      onFetched: () {},
      stopped: stopped,
    );
  }

  /// Fetches the verses in [urls], by their number in [surah], that are not on
  /// the phone, because a part that is repeated would otherwise be streamed
  /// again in every round. They take the place of the part before, in a folder
  /// that the phone may empty. Ends early, without an error, when [stopped]
  /// completes.
  Future<void> fetchForRepeating(
    int surah,
    Map<int, String> urls, {
    required Future<void> stopped,
  }) async {
    final root = Directory(await _repeated);
    final folder = Directory('${root.path}/$surah');
    final wanted = {for (final verse in urls.keys) '${folder.path}/$verse.mp3'};
    if (await root.exists()) {
      await for (final entry in root.list(recursive: true)) {
        if (entry is File && !wanted.contains(entry.path)) await entry.delete();
      }
    }
    final fileOf = await filesOf(surah);
    final missing = Queue.of(urls.keys.where((verse) => fileOf(verse) == null));
    if (missing.isEmpty) return;
    await folder.create(recursive: true);
    await _fetchAll(
      missing,
      folder,
      urlOf: (verse) => urls[verse]!,
      onFetched: () {},
      stopped: stopped,
      // Somebody waits, and what is missing is streamed.
      attempts: 1,
    );
  }

  /// Puts the files of [verses] into [folder], a few at a time. Returns whether
  /// it came to the end before [stopped] completed.
  Future<bool> _fetchAll(
    Queue<int> verses,
    Directory folder, {
    required String Function(int verse) urlOf,
    required void Function() onFetched,
    required Future<void> stopped,
    int attempts = 3,
  }) async {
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
      while (!isOver && verses.isNotEmpty) {
        final verse = verses.removeFirst();
        try {
          await _fetch(
            client,
            urlOf(verse),
            '${folder.path}/$verse.mp3',
            attempts: attempts,
            isOver: () => isOver,
          );
          if (!isOver) onFetched();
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
    return !isOver;
  }

  Future<void> _fetch(
    http.Client client,
    String url,
    String path, {
    required int attempts,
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
        await _writeOut(file);
        await file.rename(path);
        return;
      } on FileSystemException {
        rethrow;
      } catch (_) {
        if (attempt == attempts || isOver()) rethrow;
        await Future<void>.delayed(pauseBeforeRetry * attempt);
      }
    }
  }

  /// Without this the name can be on the phone before what is in the file.
  static Future<void> _writeOut(File file) async {
    final opened = await file.open(mode: FileMode.append);
    try {
      await opened.flush();
    } finally {
      await opened.close();
    }
  }

  Future<void> delete(int surah) async {
    for (final name in ['$surah', '$surah$_part']) {
      final folder = Directory('${await _root}/$name');
      if (await folder.exists()) await folder.delete(recursive: true);
    }
    final rest = File('${await _root}/$basmalah.mp3');
    if ((await all()).isEmpty && await rest.exists()) await rest.delete();
  }

  static const _part = '.part';
}
