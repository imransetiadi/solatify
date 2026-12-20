import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/features/notifications/presentation/notification_readiness_text.dart';
import 'package:solatify/features/notifications/data/services/notification_service.dart';

void main() {
  final states = [
    NotificationReadiness.ready(),
    NotificationReadiness.needsNotificationPermission(),
    NotificationReadiness.inexactScheduling(),
    NotificationReadiness.unknown(),
  ];

  test('every readiness state has English text', () {
    const en = AppLocalizations(Locale('en'));
    expect(
      states.map((s) => s.status).toSet(),
      NotificationReadinessStatus.values.toSet(),
    );
    for (final s in states) {
      expect(en.readinessTitle(s), isNot(s.title));
      expect(en.readinessMessage(s), isNot(s.message));
    }
  });

  test('Indonesian keeps the service text', () {
    const id = AppLocalizations(Locale('id'));
    for (final s in states) {
      expect(id.readinessTitle(s), s.title);
      expect(id.readinessMessage(s), s.message);
    }
  });
}
