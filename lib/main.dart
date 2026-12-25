import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/navigation/kept_texts.dart';
import 'package:solatify/core/navigation/router.dart';
import 'package:solatify/core/navigation/start_page.dart';
import 'package:solatify/core/network/old_android_certificates.dart';
import 'package:solatify/core/services/time_to_act.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/core/utils/clock_time.dart';
import 'package:solatify/core/widgets/keyboard_pan.dart';
import 'package:solatify/core/widgets/save_failure_messages.dart';
import 'package:solatify/core/widgets/system_bars.dart';
import 'package:solatify/features/notifications/presentation/providers/adhan_playback_provider.dart';
import 'package:solatify/features/notifications/presentation/providers/notification_scheduler_provider.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_timezone_service.dart';
import 'package:solatify/features/prayer_schedule/presentation/prayer_times_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/place_names_provider.dart';
import 'package:solatify/features/prayer_widget/presentation/prayer_widget_provider.dart';
import 'package:solatify/features/quran/data/background_recitation.dart';
import 'package:solatify/features/settings/data/datasources/settings_local_data_source.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';
import 'package:solatify/features/settings/presentation/widgets/interrupted_file_choice.dart';
import 'package:solatify/features/tracker/presentation/providers/excused_days_provider.dart';
import 'package:solatify/features/tracker/presentation/providers/prayed_ticks_provider.dart';
import 'package:solatify/features/tracker/presentation/providers/tracker_provider.dart';

void main() {
  // Run everything inside a guarded zone so that any uncaught async error
  // (common cause of crash-on-relaunch after force-close) is logged instead
  // of terminating the app.
  runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();

      // Replace the default red error screen with a friendly, themed widget so
      // a single widget build error never shows a full-screen crash.
      ErrorWidget.builder = (FlutterErrorDetails details) {
        FlutterError.presentError(details);
        return const _AppErrorView();
      };

      // Catch framework errors without crashing the app.
      FlutterError.onError = (FlutterErrorDetails details) {
        FlutterError.presentError(details);
        debugPrint('FlutterError captured: ${details.exceptionAsString()}');
      };

      // Catch errors from the platform/engine layer (Dart 3 API).
      PlatformDispatcher.instance.onError = (error, stack) {
        debugPrint('PlatformDispatcher error captured: $error');
        return true; // handled — do not crash
      };

      // Initialize date formatting; tolerate failures individually.
      try {
        await initializeDateFormatting('id_ID', null);
        await initializeDateFormatting('en_US', null);
      } catch (e) {
        debugPrint('Date formatting init error: $e');
      }

      // Initialize Hive with recovery for corrupt boxes after force-close.
      try {
        await HiveService.init();
      } catch (e) {
        debugPrint('Hive init error: $e. Attempting recovery...');
        await HiveService.ensureBoxesOpen();
      }

      await trustLetsEncryptOnOldAndroid();

      await BackgroundRecitation.init(
        language: SettingsLocalDataSourceImpl().getSettings().language,
      );

      // Used to pick the right timezone for locations whose country name
      // (in the device language) is not recognised.
      // A slow answer must not delay the start.
      await PrayerTimezoneService.loadDeviceTimezone().timeout(
        const Duration(milliseconds: 300),
        onTimeout: () {},
      );

      LicenseRegistry.addLicense(() async* {
        yield LicenseEntryWithLineBreaks(const [
          'Amiri Quran',
        ], await rootBundle.loadString('assets/fonts/AmiriQuran-OFL.txt'));
      });

      final container = ProviderContainer();
      try {
        await prepareStartPage(goRouter, container);
      } catch (e) {
        // The splash page then leads the way.
        debugPrint('Start page error: $e');
      }

      runApp(
        UncontrolledProviderScope(
          container: container,
          child: const SolatifyApp(),
        ),
      );
    },
    (error, stack) {
      // Last-resort handler for anything that escaped the zone.
      debugPrint('Uncaught zone error: $error\n$stack');
    },
  );
}

/// Friendly themed fallback shown if a widget fails to build, instead of the
/// default grey/red crash box. Uses the app's red accent.
class _AppErrorView extends StatelessWidget {
  const _AppErrorView();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Material(
      color: AppTheme.lightBg,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.error_outline,
                color: AppTheme.redAccent,
                size: 48,
              ),
              const SizedBox(height: 16),
              Text(
                l.appErrorTitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppTheme.textDark,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l.appErrorMessage,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppTheme.textMuted, fontSize: 14),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Upper bound for the system text size. Raised from 1.25 so low-vision users
/// get noticeably larger text; key screens were checked for overflow at 1.5
/// on a 360 dp wide phone. Beyond that some cards would need reflowing.
const double _maxTextScale = 1.5;

class SolatifyApp extends ConsumerStatefulWidget {
  const SolatifyApp({super.key});

  @override
  ConsumerState<SolatifyApp> createState() => _SolatifyAppState();
}

class _SolatifyAppState extends ConsumerState<SolatifyApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Start listening for the full adhan (iOS) right away, so an adhan
    // started by tapping its notification on a cold start is picked up.
    ref.read(adhanPlaybackProvider);
    // Fetches the prayers that were ticked on their notification.
    ref.read(prayedTicksProvider);
    unawaited(TimeToAct.read());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Re-ensure Hive boxes are open and stable when app resumes
      _reopenHiveBoxes();
      _refreshAfterResume();
      unawaited(TimeToAct.read());
    }
  }

  /// The midnight rollover timer may not have fired while the app was in the
  /// background, so recalculate a stale schedule before rescheduling
  /// notifications from it.
  /// The calendar day the app was last active on.
  DateTime _activeDay = DateUtils.dateOnly(DateTime.now());

  /// The tracker captures "today" when it is first opened. If the app stayed
  /// alive overnight, move it to the new day so ticks are not saved to
  /// yesterday's log — unless the user was looking at another date.
  void _rollTrackerOverToNewDay() {
    final today = DateUtils.dateOnly(DateTime.now());
    final previousDay = _activeDay;
    _activeDay = today;
    if (today == previousDay) return;

    if (ref.exists(trackerSelectedDateProvider)) {
      ref.read(trackerSelectedDateProvider.notifier).catchUp();
    }
    if (ref.exists(trackerProvider)) {
      final shown = ref.read(trackerProvider).valueOrNull?.date;
      final day = ref.read(trackerSelectedDateProvider);
      if (shown == null || !DateUtils.isSameDay(shown, day)) {
        ref.read(trackerProvider.notifier).loadLogForDate(day);
      }
    }
    if (ref.exists(excusedDaysProvider)) {
      unawaited(ref.read(excusedDaysProvider.notifier).catchUp());
    }
  }

  Future<void> _refreshAfterResume() async {
    _rollTrackerOverToNewDay();
    // Also on the same day: a prayer that has begun since counts from now on.
    if (ref.exists(trackerWeeklyStatsProvider)) {
      ref.invalidate(trackerWeeklyStatsProvider);
    }
    unawaited(ref.read(prayedTicksProvider.notifier).fetch());
    try {
      ref.read(prayerTimesProvider.notifier).refreshIfStale();
    } catch (e) {
      debugPrint('Error refreshing prayer times on resume: $e');
    }
    await ref
        .read(notificationSchedulerProvider.notifier)
        .refreshSchedules(force: true);
  }

  Future<void> _reopenHiveBoxes() async {
    try {
      await HiveService.ensureBoxesOpen();
    } catch (e) {
      debugPrint('Error reopening Hive boxes on resume: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    ref.watch(notificationSchedulerProvider);
    ref.watch(prayerWidgetSyncProvider);
    ref.watch(placeNamesProvider);
    final uses24Hours = ref.watch(uses24HoursProvider);

    return MaterialApp.router(
      title: 'Solatify',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: settings.themeMode,
      locale: Locale(settings.language == 'en' ? 'en' : 'id'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: goRouter,
      restorationScopeId: placeScopeId,
      scrollBehavior: const SolatifyScrollBehavior(),
      builder: (context, child) {
        final mediaQuery = MediaQuery.of(context);
        final clampedScale = mediaQuery.textScaler
            .scale(1)
            .clamp(0.9, _maxTextScale)
            .toDouble();

        return MediaQuery(
          data: mediaQuery.copyWith(
            textScaler: TextScaler.linear(clampedScale),
            alwaysUse24HourFormat: uses24Hours,
          ),
          child: SaveFailureMessages(
            child: InterruptedFileChoice(
              child: KeptTexts(
                child: SystemBars(
                  child: KeyboardPan(child: child ?? const SizedBox.shrink()),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class SolatifyScrollBehavior extends MaterialScrollBehavior {
  const SolatifyScrollBehavior();

  // Flutter's own set also has the kind that Android's Voice Access scrolls
  // with; only the mouse is missing from it.
  @override
  Set<PointerDeviceKind> get dragDevices => {
    ...super.dragDevices,
    PointerDeviceKind.mouse,
  };
}
