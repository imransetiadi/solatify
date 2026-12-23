import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/widgets/glass_container.dart';
import 'package:solatify/core/widgets/responsive_layout.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/features/notifications/data/services/notification_service.dart';
import 'package:solatify/features/notifications/domain/entities/adhan_problem.dart';
import 'package:solatify/features/notifications/presentation/providers/adhan_problem_provider.dart';
import 'package:solatify/features/notifications/presentation/providers/notification_scheduler_provider.dart';
import 'package:solatify/features/settings/domain/entities/settings_state.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

/// Says why the adhan will not sound and how to fix it. Takes no room while
/// all is well. It cannot be closed: it goes when it is fixed, or when the
/// adhan is turned off.
class AdhanProblemNotice extends ConsumerWidget {
  const AdhanProblemNotice({super.key, this.margin = EdgeInsets.zero});

  final EdgeInsets margin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final problem = ref.watch(adhanProblemProvider);
    if (problem == null) return const SizedBox.shrink();

    final l = AppLocalizations.of(context);
    final withAdhan = ref.watch(
      settingsProvider.select(
        (settings) =>
            settings.notificationSoundMode ==
            SettingsState.defaultNotificationSoundMode,
      ),
    );
    final style = TextStyle(
      color: SolatifyColors.text(context),
      fontSize: SolatifyType.body,
      height: 1.4,
    );
    return Padding(
      padding: margin,
      child: GlassContainer(
        borderRadius: SolatifyRadius.lg,
        borderColor: SolatifyColors.warning(context).withValues(alpha: 0.45),
        padding: ResponsiveLayout.cardPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MergeSemantics(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.notifications_off_outlined,
                    size: SolatifyIconSize.cardIcon,
                    color: SolatifyColors.warning(context),
                  ),
                  const SizedBox(width: SolatifySpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.adhanProblemTitle(problem, withAdhan: withAdhan),
                          style: style.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: SolatifySpacing.xs),
                        Text(l.adhanProblemReason(problem), style: style),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: SolatifySpacing.sm),
            // No gap: the buttons bring their own, and both then fit in a row
            // on a narrow phone.
            Wrap(
              children: [
                TextButton(
                  onPressed: () => _fix(context, ref, problem),
                  child: Text(l.adhanProblemFix(problem)),
                ),
                TextButton(
                  onPressed: () {
                    SolatifyHaptics.light();
                    ref
                        .read(settingsProvider.notifier)
                        .updateAdhanNotificationsEnabled(false);
                  },
                  child: Text(l.adhanTurnOff(withAdhan: withAdhan)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _fix(
    BuildContext context,
    WidgetRef ref,
    AdhanProblem problem,
  ) async {
    SolatifyHaptics.light();
    final messenger = ScaffoldMessenger.of(context);
    final l = AppLocalizations.of(context);
    final service = NotificationService();
    final done = switch (problem) {
      // Android and iOS ask only while the user has not refused for good;
      // after that the page in the settings of the phone is the only way.
      AdhanProblem.notificationsOff =>
        await service.ensureNotificationPermission() ||
            await service.openPlatformNotificationSettings(),
      AdhanProblem.categoryOff =>
        await service.openPlatformNotificationSettings(),
      AdhanProblem.notOnTime => await service.openAndroidExactAlarmSettings(),
      AdhanProblem.totalSilence ||
      AdhanProblem.alarmVolumeZero => await service.openAndroidSoundSettings(),
      AdhanProblem.softer || AdhanProblem.cutShort =>
        await service.openAndroidBatteryOptimizationSettings(),
    };
    if (!done) {
      messenger.showSnackBar(
        SnackBar(content: Text(l.notificationPermissionError)),
      );
      return;
    }
    if (!context.mounted) return;
    // Back from a settings page the app refreshes both by itself; after the
    // question of the system it stays on this page.
    await ref.read(adhanProblemProvider.notifier).refresh();
    if (!context.mounted) return;
    await ref
        .read(notificationSchedulerProvider.notifier)
        .refreshSchedules(force: true);
  }
}
