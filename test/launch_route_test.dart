import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:solatify/core/navigation/app_routes.dart';
import 'package:solatify/features/onboarding/presentation/screens/splash_screen.dart';
import 'package:solatify/features/settings/data/datasources/settings_local_data_source.dart';
import 'package:solatify/features/settings/data/repositories/settings_repository_impl.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

/// Android stops the app in the background and starts it again when a
/// notification is tapped: the splash screen then goes on to its page.
void main() {
  const channel = MethodChannel('solatify/android_prayer_alarms');

  Future<String> openedAfterSplash(
    WidgetTester tester, {
    required String? tapped,
    bool onboardingCompleted = true,
  }) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async => call.method == 'takeOpenedRoute' ? tapped : null,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    final router = GoRouter(
      initialLocation: AppRoutes.splash,
      routes: [
        GoRoute(
          path: AppRoutes.splash,
          builder: (_, _) => const SplashScreen(),
        ),
        for (final path in [
          AppRoutes.home,
          AppRoutes.onboarding,
          AppRoutes.dhikr,
          AppRoutes.schedule,
        ])
          GoRoute(path: path, builder: (_, _) => Text(path)),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          settingsProvider.overrideWith(
            (ref) => _Settings(onboardingCompleted: onboardingCompleted),
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    return router.state.uri.path;
  }

  testWidgets('the page of the tapped notification opens', (tester) async {
    expect(
      await openedAfterSplash(tester, tapped: AppRoutes.dhikr),
      AppRoutes.dhikr,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a normal start opens Home', (tester) async {
    expect(await openedAfterSplash(tester, tapped: null), AppRoutes.home);
  });

  testWidgets('a first start still begins with the introduction', (
    tester,
  ) async {
    expect(
      await openedAfterSplash(
        tester,
        tapped: AppRoutes.schedule,
        onboardingCompleted: false,
      ),
      AppRoutes.onboarding,
    );
  });

  test('Android keeps the page until the splash screen asks for it', () {
    final activity = File(
      'android/app/src/main/kotlin/com/solatify/app/solatify/MainActivity.kt',
    ).readAsStringSync();
    expect(activity, contains('openedRoute = it'));
    expect(activity, contains('"takeOpenedRoute"'));
  });
}

class _Settings extends SettingsNotifier {
  _Settings({required bool onboardingCompleted})
    : super(
        const SettingsRepositoryImpl(
          localDataSource: SettingsLocalDataSourceImpl(),
        ),
      ) {
    state = state.copyWith(onboardingCompleted: onboardingCompleted);
  }
}
