import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:solatify/core/navigation/app_routes.dart';
import 'package:solatify/features/notifications/data/services/notification_service.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

/// Under this name Android keeps the place in the app, for when it ends the app
/// in the background to free memory. Opened again, the app is on the same page,
/// and in a surah at the same verse. After it was swiped away it starts anew.
const placeScopeId = 'app';

/// Chooses the page that [router] starts on and reads what it shows. Called
/// before the first frame, so the start picture of the phone, with the logo,
/// stays until that page can be drawn whole.
///
/// Only people who use the app for the first time see the splash page, which
/// leads to the introduction. Everybody else is on Home at once, or on the
/// page of the notification that started the app. The kept place, if there is
/// one, then takes the place of Home.
Future<void> prepareStartPage(
  GoRouter router,
  ProviderContainer container,
) async {
  if (!container.read(settingsProvider).onboardingCompleted) return;
  await container.read(locationProvider.notifier).savedPlaceRead;

  // The home-screen widget and the prayer alarms name their page themselves.
  final named = router.routeInformationProvider.value.uri.path;
  final tapped = named == AppRoutes.splash
      ? await NotificationService().takeLaunchRoute()
      : named;
  if (tapped != null) await _forgetPlace();
  if (tapped != named) router.go(tapped ?? AppRoutes.home);
}

/// The page that was asked for now counts, not the one of the last time.
Future<void> _forgetPlace() async {
  final kept = await ServicesBinding.instance.restorationManager.rootBucket;
  kept?.claimChild(placeScopeId, debugOwner: 'start page').dispose();
}
