import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/features/notifications/data/services/notification_service.dart';
import 'package:solatify/features/notifications/domain/entities/adhan_problem.dart';
import 'package:solatify/features/settings/domain/entities/settings_state.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

/// Asks the phone. A provider so tests can answer.
final adhanProblemCheckProvider =
    Provider<Future<AdhanProblem?> Function(String soundMode)>(
      (ref) => (soundMode) async {
        final service = NotificationService();
        final readiness = await service.getReadinessStatus();
        return switch (readiness.status) {
          NotificationReadinessStatus.needsNotificationPermission =>
            AdhanProblem.notificationsOff,
          NotificationReadinessStatus.unknown => null,
          NotificationReadinessStatus.ready ||
          NotificationReadinessStatus.inexactScheduling =>
            await service.isPrayerCategoryOff(soundMode)
                ? AdhanProblem.categoryOff
                : readiness.status != NotificationReadinessStatus.ready
                ? AdhanProblem.notOnTime
                : soundMode == SettingsState.defaultNotificationSoundMode
                ? await service.adhanProblemWhileRestricted()
                : null,
        };
      },
    );

/// The problem to show, or null when the adhan can sound or is off in the
/// app. Asked again when the app comes back, since all of it is changed in
/// the settings of the phone.
class AdhanProblemNotifier extends StateNotifier<AdhanProblem?>
    with WidgetsBindingObserver {
  AdhanProblemNotifier(this._check) : super(null) {
    WidgetsBinding.instance.addObserver(this);
    refresh();
  }

  final Future<AdhanProblem?> Function()? _check;

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    if (lifecycle == AppLifecycleState.resumed) refresh();
  }

  Future<void> refresh() async {
    final problem = await _check?.call();
    if (mounted) state = problem;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

final adhanProblemProvider =
    StateNotifierProvider.autoDispose<AdhanProblemNotifier, AdhanProblem?>((
      ref,
    ) {
      final (:enabled, :soundMode) = ref.watch(
        settingsProvider.select(
          (settings) => (
            enabled: settings.adhanNotificationsEnabled,
            soundMode: settings.notificationSoundMode,
          ),
        ),
      );
      final check = ref.watch(adhanProblemCheckProvider);
      return AdhanProblemNotifier(enabled ? () => check(soundMode) : null);
    });
