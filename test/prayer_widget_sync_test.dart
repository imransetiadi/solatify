import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/features/prayer_widget/domain/android_prayer_widget_service.dart';
import 'package:solatify/features/prayer_widget/presentation/prayer_widget_provider.dart';
import 'package:solatify/features/settings/domain/entities/settings_state.dart';
import 'package:solatify/features/settings/domain/repositories/settings_repository.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

/// Stands in for the prayer times the app calculates.
final _schedule = StateProvider<String>((ref) => '');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<String> sent;

  setUp(() {
    sent = [];
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(AndroidPrayerWidgetService.channel, (
          call,
        ) async {
          sent.add((call.arguments as Map)['schedule'] as String);
          return true;
        });
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(AndroidPrayerWidgetService.channel, null);
  });

  Future<ProviderContainer> start({
    required bool onboarded,
    String schedule = '',
  }) async {
    final container = ProviderContainer(
      overrides: [
        settingsProvider.overrideWith(
          (ref) => SettingsNotifier(_FixedSettings(onboarded: onboarded)),
        ),
        prayerWidgetPayloadProvider.overrideWith(
          (ref) => PrayerWidgetPayload(
            nextPrayerName: 'Magrib',
            nextPrayerTimeLabel: '18:09',
            countdownLabel: '18:09',
            locationLabel: 'Jakarta',
            hijriLabel: '',
            schedule: ref.watch(_schedule),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.read(_schedule.notifier).state = schedule;
    container.listen(prayerWidgetSyncProvider, (_, _) {});
    await pumpEventQueue();
    return container;
  }

  test('sends the schedule at every start, even when it does not change, '
      'without Home being open', () async {
    await start(onboarded: true, schedule: 'Magrib|1|18:09');
    expect(sent, ['Magrib|1|18:09']);
  });

  test('waits for calculated times, then sends each change once', () async {
    final container = await start(onboarded: true);
    expect(sent, isEmpty);

    container.read(_schedule.notifier).state = 'Magrib|1|18:09';
    await pumpEventQueue();
    container.read(_schedule.notifier).state = 'Magrib|2|18:10';
    await pumpEventQueue();
    expect(sent, ['Magrib|1|18:09', 'Magrib|2|18:10']);
  });

  test('sends nothing before the user has chosen a location', () async {
    await start(onboarded: false, schedule: 'Magrib|1|18:09');
    expect(sent, isEmpty);
  });
}

class _FixedSettings implements SettingsRepository {
  _FixedSettings({required this.onboarded});

  final bool onboarded;

  @override
  SettingsState getSettings() => SettingsState(
    themeMode: ThemeMode.light,
    language: 'id',
    calculationMethod: 'Kemenag',
    onboardingCompleted: onboarded,
    adhanNotificationsEnabled: true,
    prayerOffsets: const {},
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
