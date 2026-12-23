import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:solatify/core/backup/backup_service.dart';

class BackupState {
  const BackupState({this.isRead = false, this.last, this.laterSince});

  /// False until the dates have been read.
  final bool isRead;

  /// When the user last kept a backup, or null if never.
  final DateTime? last;

  /// When the user last put the reminder off.
  final DateTime? laterSince;

  bool isStale(DateTime now) => BackupService.isStale(last, now);

  /// Whether to remind of a backup outside Settings.
  bool asksFor(DateTime now) =>
      isRead && isStale(now) && BackupService.isStale(laterSince, now);
}

final backupServiceProvider = Provider<BackupService>(
  (ref) => const BackupService(),
);

/// Lets the user keep a file somewhere, and returns whether they did.
typedef FileSaver =
    Future<bool> Function({
      required String name,
      required String contents,
      required String title,
      Rect? origin,
    });

/// Its own provider so that tests need no phone.
final backupSaverProvider = Provider<FileSaver>((ref) => saveBackupFile);

@visibleForTesting
const saveFileChannel = MethodChannel('solatify/android_save_file');

/// On Android with the "save as" screen: the share sheet there only has other
/// apps, not the phone itself. On iPhone the share sheet has "Save to Files".
@visibleForTesting
Future<bool> saveBackupFile({
  required String name,
  required String contents,
  required String title,
  Rect? origin,
}) async {
  const type = 'application/json';
  if (defaultTargetPlatform == TargetPlatform.android) {
    try {
      return await saveFileChannel.invokeMethod<bool>('save', {
            'name': name,
            'type': type,
            'contents': contents,
          }) ??
          false;
    } on PlatformException catch (error) {
      if (error.code != 'no_chooser') rethrow;
      debugPrint('No "save as" screen, sharing instead: ${error.message}');
    }
  }
  final folder = await getTemporaryDirectory();
  final file = File('${folder.path}/$name');
  await file.writeAsString(contents);
  final result = await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path, mimeType: type)],
      title: title,
      sharePositionOrigin: origin,
    ),
  );
  // Dismissing the share sheet saves nothing; anything else may have.
  return result.status != ShareResultStatus.dismissed;
}

class BackupNotifier extends StateNotifier<BackupState> {
  BackupNotifier(this._service, this._save) : super(const BackupState()) {
    _read();
  }

  final BackupService _service;
  final FileSaver _save;

  Future<void> _read() async {
    try {
      final last = await _service.lastBackupAt();
      final laterSince = await _service.reminderPutOffAt();
      if (!mounted) return;
      state = BackupState(isRead: true, last: last, laterSince: laterSince);
    } catch (error) {
      debugPrint('Could not read last backup date: $error');
    }
  }

  /// Makes a backup and lets the user keep it, and returns whether they did.
  /// On a tablet the share sheet points to [origin].
  Future<bool> backUp({required String title, Rect? origin}) async {
    final stamp = DateTime.now().toIso8601String().substring(0, 10);
    final isKept = await _save(
      name: 'solatify-backup-$stamp.json',
      contents: await _service.export(),
      title: title,
      origin: origin,
    );
    if (!isKept) return false;
    await _service.recordBackup();
    await _read();
    return true;
  }

  Future<void> remindLater() async {
    await _service.putReminderOff();
    await _read();
  }
}

final backupProvider = StateNotifierProvider<BackupNotifier, BackupState>(
  (ref) => BackupNotifier(
    ref.watch(backupServiceProvider),
    ref.watch(backupSaverProvider),
  ),
);
