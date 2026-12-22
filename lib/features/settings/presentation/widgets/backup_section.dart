import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:solatify/core/backup/backup_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/theme/arabic_text_size.dart';
import 'package:solatify/core/widgets/responsive_layout.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/quran/presentation/khatam_provider.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';
import 'package:solatify/features/tracker/presentation/providers/excused_days_provider.dart';
import 'package:solatify/features/tracker/presentation/providers/fasting_provider.dart';
import 'package:solatify/features/tracker/presentation/providers/owed_prayers_provider.dart';
import 'package:solatify/features/tracker/presentation/providers/tracker_provider.dart';
import 'package:solatify/features/settings/presentation/widgets/settings_tiles.dart';

/// Reloads every provider that caches data a restore replaces (settings,
/// location, tracker, custom habits, Qur'an bookmarks and reader
/// preferences), so the restored data shows without reopening the app.
/// Notifications reschedule on their own when settings and location change.
void refreshRestoredData(void Function(ProviderOrFamily provider) invalidate) {
  for (final provider in <ProviderOrFamily>[
    settingsProvider,
    arabicTextSizeProvider,
    locationProvider,
    trackerProvider,
    excusedDaysProvider,
    trackerWeeklyStatsProvider,
    customHabitProvider,
    customHabitTargetProvider,
    fastingProvider,
    owedPrayersProvider,
    quranBookmarksProvider,
    khatamPlanProvider,
    quranReaderPreferencesProvider,
  ]) {
    invalidate(provider);
  }
}

/// Settings section to back up the user's data to a file and restore it,
/// e.g. when moving to a new phone.
class BackupSection extends ConsumerStatefulWidget {
  const BackupSection({super.key, this.service = const BackupService()});

  final BackupService service;

  @override
  ConsumerState<BackupSection> createState() => _BackupSectionState();
}

class _BackupSectionState extends ConsumerState<BackupSection> {
  bool _busy = false;
  DateTime? _lastBackup;

  @override
  void initState() {
    super.initState();
    _loadLastBackup();
  }

  Future<void> _loadLastBackup() async {
    try {
      final last = await widget.service.lastBackupAt();
      if (mounted) setState(() => _lastBackup = last);
    } catch (error) {
      debugPrint('Could not read last backup date: $error');
    }
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _backUp() async {
    final l = AppLocalizations.of(context);
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    setState(() => _busy = true);
    try {
      final json = await widget.service.export();
      final dir = await getTemporaryDirectory();
      final stamp = DateTime.now().toIso8601String().substring(0, 10);
      final file = File('${dir.path}/solatify-backup-$stamp.json');
      await file.writeAsString(json);
      final result = await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/json')],
          title: l.backupData,
          sharePositionOrigin: origin,
        ),
      );
      // Dismissing the share sheet saves nothing; anything else may have.
      if (result.status != ShareResultStatus.dismissed) {
        await widget.service.recordBackup();
        await _loadLastBackup();
      }
    } catch (error) {
      debugPrint('Backup failed: $error');
      _snack(l.backupFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    final l = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.restoreData),
        content: Text(l.restoreConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.restoreAction),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      final picked = await openFile(
        acceptedTypeGroups: const [
          XTypeGroup(
            label: 'JSON',
            extensions: ['json'],
            mimeTypes: ['application/json'],
            uniformTypeIdentifiers: ['public.json'],
          ),
        ],
      );
      if (picked == null) return;
      await widget.service.restore(await picked.readAsString());
      refreshRestoredData(ref.invalidate);
      _snack(l.restoreDone);
    } on BackupException catch (error) {
      _snack(l.restoreError(error.error));
    } catch (error) {
      debugPrint('Restore failed: $error');
      _snack(l.restoreError(BackupError.notJson));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SettingsSectionHeader(
          title: l.dataBackup,
          icon: Icons.backup_outlined,
          description: l.dataBackupNote,
        ),
        const SizedBox(height: ResponsiveLayout.itemGap),
        SettingsGroup(
          children: [
            SettingsTile(
              icon: Icons.upload_file_outlined,
              title: l.backupData,
              value: _lastBackup == null
                  ? l.neverBackedUp
                  : l.lastBackup(
                      DateFormat.yMMMd(
                        l.isEnglish ? 'en_US' : 'id_ID',
                      ).format(_lastBackup!),
                    ),
              highlightValue: BackupService.isStale(
                _lastBackup,
                DateTime.now(),
              ),
              onTap: _busy
                  ? null
                  : () {
                      SolatifyHaptics.selection();
                      _backUp();
                    },
            ),
            SettingsTile(
              icon: Icons.settings_backup_restore_rounded,
              title: l.restoreData,
              onTap: _busy
                  ? null
                  : () {
                      SolatifyHaptics.selection();
                      _restore();
                    },
            ),
          ],
        ),
      ],
    );
  }
}
