import 'dart:io';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:solatify/core/backup/backup_service.dart';

class BackupState {
  const BackupState({this.isRead = false, this.last, this.laterSince});

  /// False until the dates have been read.
  final bool isRead;

  /// When the user last shared a backup, or null if never.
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

/// Hands a file to the share sheet. Its own provider so that tests need no
/// share sheet.
typedef FileSharer =
    Future<ShareResultStatus> Function({
      required String name,
      required String contents,
      required String title,
      Rect? origin,
    });

final backupSharerProvider = Provider<FileSharer>(
  (ref) => ({required name, required contents, required title, origin}) async {
    final folder = await getTemporaryDirectory();
    final file = File('${folder.path}/$name');
    await file.writeAsString(contents);
    final result = await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/json')],
        title: title,
        sharePositionOrigin: origin,
      ),
    );
    return result.status;
  },
);

class BackupNotifier extends StateNotifier<BackupState> {
  BackupNotifier(this._service, this._share) : super(const BackupState()) {
    _read();
  }

  final BackupService _service;
  final FileSharer _share;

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

  /// Opens the share sheet with a new backup. On a tablet it points to
  /// [origin].
  Future<void> backUp({required String title, Rect? origin}) async {
    final stamp = DateTime.now().toIso8601String().substring(0, 10);
    final status = await _share(
      name: 'solatify-backup-$stamp.json',
      contents: await _service.export(),
      title: title,
      origin: origin,
    );
    // Dismissing the share sheet saves nothing; anything else may have.
    if (status == ShareResultStatus.dismissed) return;
    await _service.recordBackup();
    await _read();
  }

  Future<void> remindLater() async {
    await _service.putReminderOff();
    await _read();
  }
}

final backupProvider = StateNotifierProvider<BackupNotifier, BackupState>(
  (ref) => BackupNotifier(
    ref.watch(backupServiceProvider),
    ref.watch(backupSharerProvider),
  ),
);
