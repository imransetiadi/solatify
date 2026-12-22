import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/navigation/app_routes.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/features/hijri_calendar/presentation/screens/hijri_calendar_screen.dart';
import 'package:solatify/features/mosque/presentation/screens/nearby_mosque_screen.dart';
import 'package:solatify/features/prayer_guide/presentation/screens/prayer_guide_screen.dart';
import 'package:solatify/features/qibla/presentation/screens/qibla_screen.dart';
import 'package:solatify/features/settings/presentation/screens/notification_health_screen.dart';
import 'package:solatify/features/settings/presentation/screens/settings_screen.dart';
import 'package:solatify/features/tracker/presentation/screens/tracker_screen.dart';
import 'package:solatify/features/tracker/presentation/providers/tracker_provider.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_prayer_checklist.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('routed_screen_smoke_test');
    Hive.init(tempDir.path);
    await initializeDateFormatting('id_ID', null);
    await initializeDateFormatting('en_US', null);
    await Hive.openBox<dynamic>(HiveService.settingsBoxName);
    await Hive.openBox<dynamic>(HiveService.trackerBoxName);
    await Hive.openBox<dynamic>(HiveService.locationBoxName);
    await Hive.openBox<dynamic>(HiveService.scheduleBoxName);
    await Hive.openBox<dynamic>(HiveService.quranIndexBoxName);
    await Hive.openBox<dynamic>(HiveService.quranDetailBoxName);
    await Hive.openBox<dynamic>(HiveService.quranBookmarksBoxName);
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  Widget wrap(Widget child) {
    return ProviderScope(child: MaterialApp(home: child));
  }

  Widget wrapDark(Widget child) {
    return ProviderScope(
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: ThemeMode.dark,
        home: child,
      ),
    );
  }

  testWidgets('Qibla screen renders', (tester) async {
    await tester.pumpWidget(wrap(const QiblaScreen()));

    await tester.pumpAndSettle();

    expect(find.text('Arah Kiblat'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('Qibla heading source is isolated behind adapter', () {
    final qiblaScreen = File(
      'lib/features/qibla/presentation/screens/qibla_screen.dart',
    ).readAsStringSync();
    final qiblaProvider = File(
      'lib/features/qibla/presentation/providers/qibla_heading_provider.dart',
    ).readAsStringSync();
    final qiblaAdapter = File(
      'lib/features/qibla/data/repositories/native_compass_qibla_heading_repository.dart',
    ).readAsStringSync();

    expect(
      qiblaScreen,
      isNot(
        contains(
          "import 'package:flutter_compass_v2/flutter_compass_v2.dart';",
        ),
      ),
    );
    expect(qiblaScreen, isNot(contains('FlutterCompass.events')));
    expect(qiblaScreen, contains('qiblaHeadingProvider'));
    expect(qiblaProvider, contains('qiblaHeadingRepositoryProvider'));
    // The compass comes from the app's own native channel, not a plugin.
    expect(qiblaAdapter, contains("EventChannel('solatify/compass')"));
    expect(qiblaProvider, contains('StreamProvider.autoDispose'));
  });

  testWidgets('Dark mode key routed screens render without contrast errors', (
    tester,
  ) async {
    for (final screen in const [QiblaScreen(), SettingsScreen()]) {
      await tester.pumpWidget(wrapDark(screen));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    }
  });

  test('Home screen source no longer renders tracker checklist', () {
    final source = File(
      'lib/features/home/presentation/screens/home_screen.dart',
    ).readAsStringSync();

    expect(source, isNot(contains('Ceklis Ibadah Hari Ini')));
    expect(source, isNot(contains('trackerProvider')));
  });

  test('Home screen source renders prayer countdown card', () {
    final source = File(
      'lib/features/home/presentation/screens/home_screen.dart',
    ).readAsStringSync();

    expect(source, contains('_PrayerCountdownCard'));
    expect(source, contains('remainingTime'));
    expect(source, contains('headingToPrayer'));
  });

  testWidgets('Tracker explains why a future prayer cannot be checked', (
    tester,
  ) async {
    final now = DateTime.now();
    final later = DateTime(now.year, now.month, now.day, 23, 59, 59);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          trackerTodayTimesProvider.overrideWithValue({
            'subuh': DateTime(now.year, now.month, now.day),
            'dzuhur': later,
            'ashar': later,
            'magrib': later,
            'isya': later,
          }),
          trackerProvider.overrideWith(
            (ref) =>
                _InMemoryTrackerNotifier(ref.watch(trackerRepositoryProvider)),
          ),
        ],
        child: const MaterialApp(home: TrackerScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final isyaRow = find.descendant(
      of: find.byType(TrackerPrayerChecklist),
      matching: find.text('Isya'),
    );
    await tester.ensureVisible(isyaRow);
    await tester.pumpAndSettle();
    await tester.tap(isyaRow);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(
      find.text('Isya belum masuk waktu. Bisa ditandai mulai 23:59.'),
      findsOneWidget,
    );
    expect(find.text('Isya ditandai selesai'), findsNothing);
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('Tracker undo SnackBar dismisses itself after its timeout', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          trackerTodayTimesProvider.overrideWithValue(const {}),
          trackerProvider.overrideWith(
            (ref) =>
                _InMemoryTrackerNotifier(ref.watch(trackerRepositoryProvider)),
          ),
        ],
        child: const MaterialApp(home: TrackerScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final subuhRow = find.descendant(
      of: find.byType(TrackerPrayerChecklist),
      matching: find.text('Subuh'),
    );
    await tester.ensureVisible(subuhRow);
    await tester.pumpAndSettle();
    await tester.tap(subuhRow);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Subuh ditandai selesai'), findsOneWidget);
    expect(find.text('Urungkan'), findsOneWidget);

    // Duration is 4 s; an action SnackBar used to persist until tapped.
    await tester.pump(const Duration(seconds: 4));
    // Exit animation.
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Subuh ditandai selesai'), findsNothing);
    expect(find.text('Urungkan'), findsNothing);
  });

  testWidgets('Tracker screen renders worship checklist', (tester) async {
    await tester.pumpWidget(wrap(const TrackerScreen()));

    await tester.pumpAndSettle();

    expect(find.text('Tracker Ibadah'), findsOneWidget);
    expect(find.text('Ceklis Ibadah Hari Ini'), findsOneWidget);
    expect(find.text('Progress Hari Ini'), findsOneWidget);
    expect(find.text('Insight 7 Hari'), findsOneWidget);
    expect(find.text('Streak'), findsOneWidget);
    expect(find.text('Terkuat'), findsOneWidget);
    expect(find.text('Perlu fokus'), findsOneWidget);
    expect(find.text('Bagikan Progress'), findsOneWidget);
    expect(find.textContaining('/5 salat'), findsOneWidget);
    expect(find.text('Status otomatis: Tepat Waktu'), findsOneWidget);
    expect(find.text('Riwayat Tracker'), findsOneWidget);
    expect(find.text('Kemarin'), findsOneWidget);
    expect(find.text('Habit Sunnah'), findsOneWidget);
    expect(find.text('Tahajud'), findsOneWidget);
    expect(find.text('Tambah Habit'), findsOneWidget);
    expect(find.text('Kelola'), findsOneWidget);
    expect(find.text('Kalender Konsistensi'), findsOneWidget);
    expect(find.text('14 hari terakhir'), findsOneWidget);

    await tester.tap(find.text('0%').first);
    await tester.pumpAndSettle();

    expect(find.text('Detail Hari'), findsOneWidget);
    expect(find.text('Pilih tanggal ini'), findsOneWidget);
    await tester.tap(find.byTooltip('Tutup'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Tambah Habit'),
      160,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Tambah Habit'));
    await tester.pumpAndSettle();

    expect(find.text('Tambah Habit Custom'), findsOneWidget);
    expect(find.text('Template Populer'), findsOneWidget);
    expect(find.text('Shalawat 100x'), findsOneWidget);
    expect(find.text('Tilawah 2 halaman'), findsOneWidget);
    expect(find.text('Target opsional'), findsOneWidget);
    expect(find.text('Satuan'), findsOneWidget);

    await tester.tap(find.text('Shalawat 100x'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(TextField, 'Shalawat 100x'), findsOneWidget);
    expect(find.widgetWithText(TextField, '100'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'kali'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Mosque screen renders', (tester) async {
    await tester.pumpWidget(wrap(const NearbyMosqueScreen()));

    await tester.pump();

    expect(find.textContaining('Masjid'), findsWidgets);
    expect(find.text('Peta Area'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Settings screen renders', (tester) async {
    await tester.pumpWidget(wrap(const SettingsScreen()));

    await tester.pumpAndSettle();

    expect(find.textContaining('Pengaturan'), findsWidgets);
    expect(find.text('NOTIFIKASI'), findsNothing);
    expect(find.text('Kirim Test Notifikasi'), findsOneWidget);
    expect(find.text('Pusat Kesehatan Notifikasi'), findsNothing);
    expect(find.text('Kirim notifikasi uji'), findsNothing);
    expect(find.text('Jadwalkan tes 2 menit'), findsNothing);
    expect(find.textContaining('Pending:'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('Settings source exposes Notification v2 controls', () {
    final source = File(
      'lib/features/settings/presentation/screens/settings_screen.dart',
    ).readAsStringSync();

    expect(source, contains('notificationPerPrayerTitle'));
    expect(source, contains('preNotificationReminder'));
    expect(source, contains('notificationSoundMode'));
    expect(source, contains('updateEnabledPrayerNotification'));
    expect(source, contains('updatePreNotificationMinutes'));
    expect(source, contains('updateNotificationSoundMode'));
    expect(source, contains('refreshSchedules(force: true)'));
    expect(source, contains('sendTestNotificationTitle'));
    expect(source, contains('_sendTestNotification'));
    expect(source, contains('showTestNotification'));
    expect(source, isNot(contains('notificationHealthEntryTitle')));
    expect(source, isNot(contains('AppRoutes.notificationHealth')));
    expect(source, contains('WidgetsBindingObserver'));
    expect(source, contains('WidgetsBinding.instance.addObserver(this)'));
    expect(source, contains('WidgetsBinding.instance.removeObserver(this)'));
    expect(source, contains('AppLifecycleState.resumed'));
    expect(source, contains('_verifyNotificationPermissionAfterReturn'));
    expect(source, contains('syncAdhanNotificationsWithPermission(false)'));
  });

  test('Settings copy avoids repeated settings wording', () {
    final localizationSource = File(
      'lib/core/localization/app_localizations.dart',
    ).readAsStringSync();

    expect(localizationSource, contains("isEnglish ? 'GENERAL' : 'UMUM'"));
    expect(localizationSource, isNot(contains('PENGATURAN UMUM')));
    expect(localizationSource, isNot(contains('GENERAL SETTINGS')));
  });

  test('AppRoutes exposes typed static and dynamic routes', () {
    expect(AppRoutes.home, '/home');
    expect(AppRoutes.schedule, '/schedule');
    expect(AppRoutes.notificationHealth, '/settings/notification-health');
    expect(AppRoutes.quranSurah(2), '/quran/surah/2');
    expect(
      AppRoutes.quranSurah(2, scrollTo: 255),
      '/quran/surah/2?scroll_to=255',
    );
  });

  test('Priority navigation uses AppRoutes instead of raw internal paths', () {
    final sourcePaths = [
      'lib/features/onboarding/presentation/screens/splash_screen.dart',
      'lib/features/onboarding/presentation/screens/get_started_screen.dart',
      'lib/features/onboarding/presentation/screens/onboarding_screen.dart',
      'lib/features/settings/presentation/screens/settings_screen.dart',
      'lib/features/islamic_content/presentation/screens/islamic_content_screen.dart',
      'lib/features/quran/presentation/screens/quran_home_screen.dart',
      'lib/features/notifications/data/services/notification_service.dart',
    ];
    final rawNavigationPatterns = [
      "context.go('/",
      'context.go("/',
      "context.push('/",
      'context.push("/',
      "context.replace('/",
      'context.replace("/',
      "goRouter.go('/",
      'goRouter.go("/',
    ];

    for (final path in sourcePaths) {
      final source = File(path).readAsStringSync();
      for (final pattern in rawNavigationPatterns) {
        expect(source, isNot(contains(pattern)), reason: path);
      }
    }
  });

  test('Priority content and detail screens use compact scaffold', () {
    final scaffoldSource = File(
      'lib/core/widgets/solatify_screen_scaffold.dart',
    ).readAsStringSync();
    final screenSources = [
      'lib/features/duas/presentation/screens/duas_screen.dart',
      'lib/features/dhikr/presentation/screens/dhikr_screen.dart',
      'lib/features/islamic_tips/presentation/screens/islamic_tips_screen.dart',
      'lib/features/asmaul_husna/presentation/screens/asmaul_husna_screen.dart',
      'lib/features/hijri_calendar/presentation/screens/hijri_calendar_screen.dart',
      'lib/features/prayer_guide/presentation/screens/prayer_guide_screen.dart',
    ].map((path) => File(path).readAsStringSync());
    final notificationHealthSource = File(
      'lib/features/settings/presentation/screens/notification_health_screen.dart',
    ).readAsStringSync();

    expect(scaffoldSource, contains('SolatifyScreenScaffold'));
    expect(scaffoldSource, contains('ResponsiveCenter'));
    for (final source in screenSources) {
      expect(source, contains('SolatifyScreenScaffold'));
      expect(source, contains('AppRoutes.islamicContent'));
    }
    expect(notificationHealthSource, contains('SolatifyScreenScaffold'));
    expect(notificationHealthSource, contains('AppRoutes.settings'));
  });

  test('Content detail screens keep symmetric responsive page padding', () {
    final screenSources = [
      'lib/features/asmaul_husna/presentation/screens/asmaul_husna_screen.dart',
      'lib/features/hijri_calendar/presentation/screens/hijri_calendar_screen.dart',
      'lib/features/islamic_tips/presentation/screens/islamic_tips_screen.dart',
    ].map((path) => File(path).readAsStringSync());

    for (final source in screenSources) {
      expect(source, contains('ResponsiveLayout.pagePadding(context)'));
      expect(source, isNot(contains('EdgeInsets.fromLTRB(0, 16, 0, 0)')));
    }
  });

  test('Notification Health Center source exposes diagnostics and actions', () {
    final source = File(
      'lib/features/settings/presentation/screens/notification_health_screen.dart',
    ).readAsStringSync();

    expect(source, contains('NotificationHealthScreen'));
    expect(source, contains('getReadinessStatus'));
    expect(source, contains('getPendingNotificationIds'));
    expect(source, contains('getNotificationHistory'));
    expect(source, contains('showTestNotification'));
    expect(source, contains('openPlatformNotificationSettings'));
    expect(source, contains('refreshSchedules(force: true)'));
    expect(source, contains('WidgetsBindingObserver'));
    expect(source, contains('WidgetsBinding.instance.addObserver(this)'));
    expect(source, contains('WidgetsBinding.instance.removeObserver(this)'));
    expect(source, contains('AppLifecycleState.resumed'));
  });

  test('Surah Detail source exposes Quran reading mode controls', () {
    final source = File(
      'lib/features/quran/presentation/screens/surah_detail_screen.dart',
    ).readAsStringSync();

    expect(source, contains('Tampilan Baca Qur'));
    expect(source, contains('Ukuran Arab'));
    expect(source, contains('Tampilkan transliterasi'));
    expect(source, contains('Tampilkan terjemahan'));
    expect(source, contains('Mode fokus'));
    expect(source, contains('Progress Surah'));
    expect(source, contains(r'Ayat $currentVerse / $totalVerses'));
  });

  test('Islamic Content source exposes global search controls', () {
    final source = File(
      'lib/features/islamic_content/presentation/screens/islamic_content_screen.dart',
    ).readAsStringSync();
    final providerSource = File(
      'lib/features/islamic_content/presentation/providers/islamic_content_search_provider.dart',
    ).readAsStringSync();

    expect(source, contains('Cari doa, dzikir, Asmaul Husna'));
    expect(source, contains('Hasil Pencarian Konten Islami'));
    expect(source, contains('Belum ada konten yang cocok'));
    expect(source, contains('context.push(item.route)'));
    expect(providerSource, contains('IslamicContentSearchItem'));
    expect(providerSource, contains('searchIslamicContentItems'));
  });

  test('Priority screens use shared Solatify state view', () {
    final stateViewSource = File(
      'lib/core/widgets/solatify_state_view.dart',
    ).readAsStringSync();
    final screenSources = [
      'lib/features/islamic_content/presentation/screens/islamic_content_screen.dart',
      'lib/features/asmaul_husna/presentation/screens/asmaul_husna_screen.dart',
      'lib/features/islamic_tips/presentation/screens/islamic_tips_screen.dart',
      'lib/features/hijri_calendar/presentation/screens/hijri_calendar_screen.dart',
      'lib/features/tracker/presentation/screens/tracker_screen.dart',
      'lib/features/quran/presentation/screens/surah_detail_screen.dart',
    ].map((path) => File(path).readAsStringSync());

    expect(stateViewSource, contains('SolatifyStateVariant'));
    expect(stateViewSource, contains('SolatifyStateView.loading'));
    expect(stateViewSource, contains('SolatifyStateView.empty'));
    expect(stateViewSource, contains('SolatifyStateView.error'));
    for (final source in screenSources) {
      expect(source, contains('SolatifyStateView'));
    }
  });

  test('Priority interactions use Solatify haptic helper', () {
    final helperSource = File(
      'lib/core/services/solatify_haptics.dart',
    ).readAsStringSync();
    final targetSources = [
      'lib/core/navigation/router.dart',
      'lib/features/tracker/presentation/screens/tracker_screen.dart',
      'lib/features/quran/presentation/screens/surah_detail_screen.dart',
      'lib/features/quran/presentation/screens/quran_home_screen.dart',
      'lib/features/islamic_content/presentation/screens/islamic_content_screen.dart',
      'lib/features/settings/presentation/screens/settings_screen.dart',
    ].map((path) => File(path).readAsStringSync());

    expect(helperSource, contains('class SolatifyHaptics'));
    expect(helperSource, contains('HapticFeedback.selectionClick'));
    expect(helperSource, contains('HapticFeedback.lightImpact'));
    expect(helperSource, contains('HapticFeedback.mediumImpact'));
    for (final source in targetSources) {
      expect(source, contains('SolatifyHaptics'));
    }
  });

  test('Android prayer widget is registered and synced from Home', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    final homeSource = File(
      'lib/features/home/presentation/screens/home_screen.dart',
    ).readAsStringSync();
    final widgetInfo = File(
      'android/app/src/main/res/xml/prayer_widget_info.xml',
    ).readAsStringSync();
    final mainActivity = File(
      'android/app/src/main/kotlin/com/solatify/app/solatify/MainActivity.kt',
    ).readAsStringSync();

    expect(manifest, contains('.widget.PrayerWidgetProvider'));
    expect(manifest, contains('@xml/prayer_widget_info'));
    expect(widgetInfo, contains('@layout/prayer_widget'));
    expect(homeSource, contains('prayerWidgetPayloadProvider'));
    expect(homeSource, contains('androidPrayerWidgetServiceProvider'));
    expect(mainActivity, contains('solatify/android_prayer_widget'));
    expect(mainActivity, contains('syncPrayerWidget'));
  });

  test('iOS prayer widget is registered and synced from Home', () {
    final project = File(
      'ios/Runner.xcodeproj/project.pbxproj',
    ).readAsStringSync();
    final appDelegate = File('ios/Runner/AppDelegate.swift').readAsStringSync();
    final widgetSource = File(
      'ios/SolatifyPrayerWidgetExtension/SolatifyPrayerWidget.swift',
    ).readAsStringSync();
    final homeSource = File(
      'lib/features/home/presentation/screens/home_screen.dart',
    ).readAsStringSync();

    expect(project, contains('SolatifyPrayerWidgetExtension'));
    expect(project, contains('com.apple.product-type.app-extension'));
    expect(project, contains('Embed App Extensions'));
    expect(project, contains('Runner/Runner.entitlements'));
    expect(appDelegate, contains('solatify/ios_prayer_widget'));
    expect(appDelegate, contains('WidgetCenter.shared.reloadTimelines'));
    expect(widgetSource, contains('StaticConfiguration'));
    expect(widgetSource, contains('group.com.solatify.app.solatify'));
    expect(homeSource, contains('iosPrayerWidgetServiceProvider'));
  });

  test('Home syncs prayer widgets only on their matching platform', () {
    final homeSource = File(
      'lib/features/home/presentation/screens/home_screen.dart',
    ).readAsStringSync();

    expect(
      homeSource,
      contains('defaultTargetPlatform == TargetPlatform.android'),
    );
    expect(homeSource, contains('defaultTargetPlatform == TargetPlatform.iOS'));
  });

  testWidgets('Notification Health Center screen renders shell', (
    tester,
  ) async {
    await tester.pumpWidget(wrap(const NotificationHealthScreen()));

    await tester.pump();

    expect(find.text('Pusat Kesehatan Notifikasi'), findsOneWidget);
    expect(find.text('Status Saat Ini'), findsOneWidget);
    expect(find.text('RIWAYAT JADWAL'), findsOneWidget);
    expect(find.text('AKSI PEMULIHAN'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Hijri calendar screen renders', (tester) async {
    await tester.pumpWidget(wrap(const HijriCalendarScreen()));

    await tester.pumpAndSettle();

    expect(find.textContaining('Hijriah'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Prayer guide screen renders', (tester) async {
    await tester.pumpWidget(wrap(const PrayerGuideScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Tuntunan Salat'), findsOneWidget);
    expect(find.textContaining('Takbiratul Ihram'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}

/// Toggles in memory only: a Hive write started inside the widget test's
/// fake clock never completes, which would hang tearDown's Hive.close().
class _InMemoryTrackerNotifier extends TrackerNotifier {
  _InMemoryTrackerNotifier(super.repository);

  @override
  Future<void> togglePrayer(String prayerKey) async {
    final log = state.value;
    if (log == null) return;
    state = AsyncValue.data(
      log.copyWith(
        prayers: {...log.prayers, prayerKey: !log.isPrayerDone(prayerKey)},
      ),
    );
  }
}
