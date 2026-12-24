import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:solatify/core/backup/backup_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/theme/arabic_text_size.dart';
import 'package:solatify/core/utils/full_storage.dart';
import 'package:solatify/core/widgets/responsive_layout.dart';
import 'package:solatify/features/dhikr/presentation/providers/dhikr_tally_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/quran/presentation/khatam_provider.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/settings/presentation/providers/backup_provider.dart';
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
    dhikrTallyProvider,
    backupProvider,
  ]) {
    invalidate(provider);
  }
}

/// Settings section to back up the user's data to a file and restore it,
/// e.g. when moving to a new phone.
class BackupSection extends ConsumerStatefulWidget {
  const BackupSection({super.key});

  @override
  ConsumerState<BackupSection> createState() => _BackupSectionState();
}

class _BackupSectionState extends ConsumerState<BackupSection> {
  bool _busy = false;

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
      final isKept = await ref
          .read(backupProvider.notifier)
          .backUp(title: l.backupData, origin: origin);
      if (isKept) _snack(l.backupDone);
    } catch (error) {
      debugPrint('Backup failed: $error');
      _snack(await backupFailureText(l));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    final l = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        semanticLabel: l.restoreData,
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
      // Choosing a file ends without an answer when the copy of it does not fit.
      if (!await hasRoomFor(BackupService.roomNeeded)) {
        _snack(l.phoneIsFull);
        return;
      }
      final picked = await openFile(
        acceptedTypeGroups: const [
          XTypeGroup(
            label: 'JSON',
            extensions: ['json'],
            // Before Android 10 phones do not know the ending ".json" and
            // take the file for "octet-stream".
            mimeTypes: ['application/json', 'application/octet-stream'],
            uniformTypeIdentifiers: ['public.json'],
          ),
        ],
      );
      if (picked == null) return;
      await ref
          .read(backupServiceProvider)
          .restore(await picked.readAsString());
      refreshRestoredData(ref.invalidate);
      _snack(l.restoreDone);
    } on BackupException catch (error) {
      _snack(l.restoreError(error.error));
    } catch (error) {
      debugPrint('Restore failed: $error');
      _snack(
        isStorageFull(error)
            ? l.phoneIsFull
            : l.restoreError(BackupError.notJson),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final backup = ref.watch(backupProvider);
    final last = backup.last;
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
              value: last == null
                  ? l.neverBackedUp
                  : l.lastBackup(
                      DateFormat.yMMMd(
                        l.isEnglish ? 'en_US' : 'id_ID',
                      ).format(last),
                    ),
              highlightValue: backup.isStale(DateTime.now()),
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
