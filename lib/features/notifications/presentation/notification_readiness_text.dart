import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/features/notifications/data/services/notification_service.dart';

/// Readiness text in the app language; the service only knows Indonesian.
extension NotificationReadinessText on AppLocalizations {
  String readinessTitle(NotificationReadiness r) =>
      isEnglish ? _english[r.status]!.$1 : r.title;
  String readinessMessage(NotificationReadiness r) =>
      isEnglish ? _english[r.status]!.$2 : r.message;
}

const Map<NotificationReadinessStatus, (String, String)> _english = {
  NotificationReadinessStatus.ready: (
    'Notifications on',
    'Prayer time reminders are ready.',
  ),
  NotificationReadinessStatus.needsNotificationPermission: (
    'Notification permission needed',
    'Allow notifications so prayer time reminders can appear.',
  ),
  NotificationReadinessStatus.inexactScheduling: (
    'Reminders may be late',
    'Turn on exact alarms so reminders arrive on time.',
  ),
  NotificationReadinessStatus.unknown: (
    'Check notification permission',
    'The notification status could not be confirmed.',
  ),
};
