import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/features/settings/domain/entities/settings_state.dart';
import 'package:solatify/features/settings/domain/repositories/settings_repository.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';
import 'package:solatify/features/settings/presentation/screens/notification_health_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dexterous.com/flutter/local_notifications');

  setUp(() {
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          return switch (call.method) {
            'pendingNotificationRequests' => <Map<String, Object?>>[],
            _ => true,
          };
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  Future<void> open(WidgetTester tester, {required bool remindersOn}) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          settingsProvider.overrideWith(
            (ref) => SettingsNotifier(
              _FixedSettings(
                SettingsState(
                  themeMode: ThemeMode.light,
                  language: 'id',
                  calculationMethod: 'Kemenag',
                  onboardingCompleted: true,
                  prayerOffsets: const {},
                  adhanNotificationsEnabled: remindersOn,
                ),
              ),
            ),
          ),
        ],
        child: const MaterialApp(home: NotificationHealthScreen()),
      ),
    );
    await tester.pump();
    // The first check initializes the plugin, which takes real time.
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump(const Duration(milliseconds: 50));
      if (find.byType(LinearProgressIndicator).evaluate().isEmpty) break;
    }
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('permission granted but reminders off is not called healthy', (
    tester,
  ) async {
    await open(tester, remindersOn: false);

    expect(find.text('Pengingat salat dimatikan'), findsOneWidget);
    expect(find.text('Nyalakan pengingat salat'), findsOneWidget);
    expect(find.text('Sehat'), findsNothing);
  });

  testWidgets('reminders on keeps the ready status', (tester) async {
    await open(tester, remindersOn: true);

    expect(find.text('Sehat'), findsOneWidget);
    expect(find.text('Pengingat salat dimatikan'), findsNothing);
  });
}

class _FixedSettings implements SettingsRepository {
  _FixedSettings(this._settings);

  final SettingsState _settings;

  @override
  SettingsState getSettings() => _settings;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
