import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/widgets/glass_container.dart';
import 'package:solatify/core/widgets/responsive_layout.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/features/settings/presentation/providers/backup_provider.dart';

/// Asks for a backup when there is none or the last one is old, because the
/// line in Settings that says so is only seen by who goes there. Takes no room
/// when there is nothing to ask.
class BackupReminderCard extends ConsumerStatefulWidget {
  const BackupReminderCard({super.key, this.margin = EdgeInsets.zero});

  /// Around the card, and not there when the card is not.
  final EdgeInsetsGeometry margin;

  @override
  ConsumerState<BackupReminderCard> createState() => _BackupReminderCardState();
}

class _BackupReminderCardState extends ConsumerState<BackupReminderCard> {
  bool _isBusy = false;

  Future<void> _backUp() async {
    SolatifyHaptics.selection();
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final box = context.findRenderObject() as RenderBox?;
    setState(() => _isBusy = true);
    try {
      final isKept = await ref
          .read(backupProvider.notifier)
          .backUp(
            title: l.backupData,
            origin: box == null
                ? null
                : box.localToGlobal(Offset.zero) & box.size,
          );
      if (isKept) {
        messenger.showSnackBar(SnackBar(content: Text(l.backupDone)));
      }
    } catch (error) {
      debugPrint('Backup failed: $error');
      final text = await backupFailureText(l);
      messenger.showSnackBar(SnackBar(content: Text(text)));
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final backup = ref.watch(backupProvider);
    if (!backup.asksFor(DateTime.now())) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final last = backup.last;

    return Padding(
      padding: widget.margin,
      child: GlassContainer(
        borderRadius: SolatifyRadius.lg,
        padding: ResponsiveLayout.cardPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l.backupReminderTitle,
              style: TextStyle(
                color: SolatifyColors.text(context),
                fontSize: SolatifyType.cardTitle,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: SolatifySpacing.xs),
            Text(
              [
                l.backupReminderNote,
                if (last != null)
                  '${l.lastBackup(DateFormat.yMMMd(l.isEnglish ? 'en_US' : 'id_ID').format(last))}.',
              ].join(' '),
              style: TextStyle(
                color: SolatifyColors.muted(context),
                fontSize: SolatifyType.body,
                height: 1.4,
              ),
            ),
            const SizedBox(height: SolatifySpacing.sm),
            Wrap(
              spacing: SolatifySpacing.sm,
              children: [
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, SolatifyTapTarget.min),
                  ),
                  onPressed: _isBusy ? null : _backUp,
                  child: Text(l.backupData),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, SolatifyTapTarget.min),
                  ),
                  onPressed: () {
                    SolatifyHaptics.selection();
                    ref.read(backupProvider.notifier).remindLater();
                  },
                  child: Text(l.backupReminderLater),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
