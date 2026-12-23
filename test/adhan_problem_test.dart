import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/features/home/presentation/screens/home_screen.dart';
import 'package:solatify/features/notifications/domain/entities/adhan_problem.dart';
import 'package:solatify/features/notifications/presentation/providers/adhan_problem_provider.dart';
import 'package:solatify/features/settings/domain/entities/settings_state.dart';
import 'package:solatify/features/settings/domain/repositories/settings_repository.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';
import 'package:solatify/features/settings/presentation/screens/settings_screen.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
    await initializeDateFormatting('en_US', null);
  });

  late Directory tempDir;
  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('adhan_problem_test');
    Hive.init(tempDir.path);
    await Hive.openBox<dynamic>(HiveService.settingsBoxName);
    await Hive.openBox<dynamic>(HiveService.locationBoxName);
  });
  tearDown(() async {
    await Hive.close();
    tempDir.deleteSync(recursive: true);
  });

  late AdhanProblem? problem;
  late _Settings settings;

  Future<void> open(
    WidgetTester tester,
    Widget screen, {
    bool adhanOn = true,
    String soundMode = 'adhan',
    String language = 'id',
    double width = 360,
    double textScale = 1,
  }) async {
    tester.view.physicalSize = Size(width, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    settings = _Settings(adhanOn: adhanOn, soundMode: soundMode);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          settingsRepositoryProvider.overrideWithValue(settings),
          adhanProblemCheckProvider.overrideWithValue((_) async => problem),
        ],
        child: MaterialApp(
          locale: Locale(language),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) => MediaQuery.withClampedTextScaling(
            minScaleFactor: textScale,
            maxScaleFactor: textScale,
            child: child!,
          ),
          home: screen,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  /// Leaves for the settings of the phone and comes back.
  Future<void> comeBack(WidgetTester tester) async {
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
    // Home also asks for the time zone, for 300 ms at most.
    await tester.pump(const Duration(milliseconds: 300));
  }

  for (final (name, screen) in [
    ('Home', const HomeScreen()),
    ('Settings', const SettingsScreen()),
  ]) {
    testWidgets('$name says that the adhan will not sound until it is fixed', (
      tester,
    ) async {
      problem = AdhanProblem.notificationsOff;
      await open(tester, screen);
      expect(find.text('Adzan tidak akan berbunyi'), findsOneWidget);
      expect(find.text('Izinkan notifikasi'), findsOneWidget);

      problem = null;
      await comeBack(tester);
      expect(find.text('Adzan tidak akan berbunyi'), findsNothing);
      expect(settings.getSettings().adhanNotificationsEnabled, isTrue);
    });
  }

  for (final language in ['id', 'en']) {
    for (final cause in AdhanProblem.values) {
      testWidgets('${cause.name} fits at the largest text ($language)', (
        tester,
      ) async {
        problem = cause;
        await open(
          tester,
          const SettingsScreen(),
          language: language,
          width: 320,
          textScale: 1.5,
        );
        expect(find.byIcon(Icons.notifications_off_outlined), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('the notice goes when the adhan is turned off', (tester) async {
    problem = AdhanProblem.notificationsOff;
    await open(tester, const HomeScreen());
    await tester.tap(find.text('Matikan adzan'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(settings.getSettings().adhanNotificationsEnabled, isFalse);
    expect(find.text('Adzan tidak akan berbunyi'), findsNothing);
  });

  testWidgets('no notice while the adhan is off in the app', (tester) async {
    problem = AdhanProblem.notificationsOff;
    await open(tester, const HomeScreen(), adhanOn: false);
    expect(find.text('Adzan tidak akan berbunyi'), findsNothing);
  });

  testWidgets('without the adhan sound the notice speaks of reminders', (
    tester,
  ) async {
    problem = AdhanProblem.categoryOff;
    await open(tester, const HomeScreen(), soundMode: 'beep', language: 'en');
    expect(find.text('Prayer reminders will not appear'), findsOneWidget);
    expect(find.text('Open settings'), findsOneWidget);
    expect(find.text('Turn reminders off'), findsOneWidget);
  });

  testWidgets('Android 12 without exact alarms gets its own words', (
    tester,
  ) async {
    problem = AdhanProblem.notOnTime;
    await open(tester, const HomeScreen());
    expect(
      find.text('Adzan bisa terlambat atau tidak berbunyi'),
      findsOneWidget,
    );
    expect(find.text('Buka pengaturan'), findsOneWidget);
  });

  testWidgets('a restricted app says that the adhan can be softer', (
    tester,
  ) async {
    problem = AdhanProblem.softer;
    await open(tester, const HomeScreen());
    expect(find.text('Adzan bisa lebih pelan dari biasanya'), findsOneWidget);
    expect(find.textContaining('"Baterai"'), findsOneWidget);
    expect(find.text('Buka pengaturan'), findsOneWidget);
  });

  testWidgets('a restricted app says that the adhan can stop early', (
    tester,
  ) async {
    problem = AdhanProblem.cutShort;
    await open(tester, const HomeScreen());
    expect(find.text('Adzan bisa berhenti sebelum selesai'), findsOneWidget);
    expect(find.textContaining('sekitar satu menit'), findsOneWidget);
    expect(find.text('Buka pengaturan'), findsOneWidget);
  });

  testWidgets('total silence and an alarm volume of zero are named', (
    tester,
  ) async {
    problem = AdhanProblem.totalSilence;
    await open(tester, const HomeScreen());
    expect(find.text('Adzan tidak akan berbunyi'), findsOneWidget);
    expect(find.textContaining('"senyap total"'), findsOneWidget);
    expect(find.text('Buka pengaturan'), findsOneWidget);

    problem = AdhanProblem.alarmVolumeZero;
    await comeBack(tester);
    expect(find.text('Adzan tidak akan berbunyi'), findsOneWidget);
    expect(find.textContaining('volume alarmnya nol'), findsOneWidget);
    expect(find.text('Atur volume'), findsOneWidget);
  });

  test('only the adhan asks whether it can be heard', () async {
    const alarms = MethodChannel('solatify/android_prayer_alarms');
    const plugin = MethodChannel('dexterous.com/flutter/local_notifications');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    FlutterLocalNotificationsPlatform.instance =
        AndroidFlutterLocalNotificationsPlugin();
    String? soundProblem = 'byNotification';
    messenger
      ..setMockMethodCallHandler(
        alarms,
        (call) async => call.method == 'adhanProblem' ? soundProblem : true,
      )
      ..setMockMethodCallHandler(
        plugin,
        (call) async =>
            call.method == 'getNotificationChannels' ? <Object>[] : true,
      );
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      messenger
        ..setMockMethodCallHandler(alarms, null)
        ..setMockMethodCallHandler(plugin, null);
    });
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final check = container.read(adhanProblemCheckProvider);

    expect(await check('adhan'), AdhanProblem.softer);
    expect(await check('beep'), isNull);
    soundProblem = 'cutShort';
    expect(await check('adhan'), AdhanProblem.cutShort);
    soundProblem = 'totalSilence';
    expect(await check('adhan'), AdhanProblem.totalSilence);
    soundProblem = 'alarmVolumeZero';
    expect(await check('adhan'), AdhanProblem.alarmVolumeZero);
    soundProblem = null;
    expect(await check('adhan'), isNull);
  });

  test('from Android 14 on a restricted app plays the whole adhan', () {
    final activity = File(
      'android/app/src/main/kotlin/com/solatify/app/solatify/MainActivity.kt',
    ).readAsStringSync();
    expect(
      activity,
      contains(
        'isRestricted && Build.VERSION.SDK_INT < '
        'Build.VERSION_CODES.UPSIDE_DOWN_CAKE -> "cutShort"',
      ),
    );
  });

  test('an adhan service that Android does not start counts as refused', () {
    final receiver = File(
      'android/app/src/main/kotlin/com/solatify/app/solatify/notifications/'
      'PrayerAlarmReceiver.kt',
    ).readAsStringSync();
    expect(
      receiver,
      contains('started != null'),
      reason:
          'Android 9 to 11 answer null instead of throwing; the notification '
          'would then be silent although no adhan plays',
    );
  });
}

class _Settings implements SettingsRepository {
  _Settings({required bool adhanOn, required String soundMode})
    : _state = SettingsState(
        themeMode: ThemeMode.light,
        language: 'id',
        calculationMethod: 'Kemenag',
        onboardingCompleted: true,
        prayerOffsets: const {},
        adhanNotificationsEnabled: adhanOn,
        notificationSoundMode: soundMode,
      );

  SettingsState _state;

  @override
  SettingsState getSettings() => _state;

  @override
  Future<void> updateAdhanNotificationsEnabled(bool enabled) async {
    _state = _state.copyWith(adhanNotificationsEnabled: enabled);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
