import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/navigation/app_routes.dart';
import 'package:solatify/core/navigation/router.dart';
import 'package:solatify/core/navigation/start_page.dart';
import 'package:solatify/features/dhikr/presentation/screens/dhikr_screen.dart';
import 'package:solatify/features/dhikr/presentation/widgets/dhikr_tally_view.dart';
import 'package:solatify/features/home/presentation/screens/home_screen.dart';
import 'package:solatify/features/notifications/data/services/notification_service.dart';
import 'package:solatify/features/notifications/domain/services/extra_reminder_planner.dart';
import 'package:solatify/features/notifications/domain/services/prayer_ends_planner.dart';
import 'package:solatify/features/onboarding/presentation/screens/onboarding_screen.dart';
import 'package:solatify/features/onboarding/presentation/screens/splash_screen.dart';
import 'package:solatify/features/quran/data/bundled_quran.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/quran/presentation/screens/quran_home_screen.dart';
import 'package:solatify/features/quran/presentation/screens/surah_detail_screen.dart';
import 'package:solatify/features/settings/data/datasources/settings_local_data_source.dart';
import 'package:solatify/features/settings/data/repositories/settings_repository_impl.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';
import 'package:solatify/features/tracker/presentation/providers/tracker_provider.dart';
import 'package:solatify/features/tracker/presentation/screens/tracker_screen.dart';
import 'package:solatify/main.dart';

const _alarms = MethodChannel('solatify/android_prayer_alarms');
const _notifications = MethodChannel(
  'dexterous.com/flutter/local_notifications',
);

/// What the phone answers when the app asks which tap started it.
void _phoneAnswers({String? openedRoute, String? Function()? payload}) {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(
    _alarms,
    (call) async => call.method == 'takeOpenedRoute' ? openedRoute : null,
  );
  messenger.setMockMethodCallHandler(_notifications, (call) async {
    if (call.method == 'initialize') return true;
    if (call.method != 'getNotificationAppLaunchDetails') return null;
    final tapped = payload?.call();
    return {
      'notificationLaunchedApp': tapped != null,
      if (tapped != null)
        'notificationResponse': {
          'notificationId': 1,
          'notificationResponseType': 0,
          'payload': tapped,
        },
    };
  });
  addTearDown(() {
    messenger.setMockMethodCallHandler(_alarms, null);
    messenger.setMockMethodCallHandler(_notifications, null);
  });
}

/// The page the app starts on. Android stops the app in the background and
/// starts it again when a notification is tapped: it then opens its page.
void main() {
  group('start page', () {
    Future<String> startPage({
      String? tapped,
      String named = AppRoutes.splash,
      bool onboardingCompleted = true,
    }) async {
      _phoneAnswers(openedRoute: tapped);
      final router = GoRouter(
        initialLocation: named,
        routes: [
          for (final path in [
            AppRoutes.splash,
            AppRoutes.home,
            AppRoutes.dhikr,
            AppRoutes.schedule,
          ])
            GoRoute(path: path, builder: (_, _) => Text(path)),
        ],
      );
      addTearDown(router.dispose);
      final container = ProviderContainer(
        overrides: [
          settingsProvider.overrideWith(
            (ref) => _Settings(onboardingCompleted: onboardingCompleted),
          ),
        ],
      );
      addTearDown(container.dispose);
      await prepareStartPage(router, container);
      return router.routeInformationProvider.value.uri.path;
    }

    setUp(TestWidgetsFlutterBinding.ensureInitialized);

    test('the page of the tapped notification opens', () async {
      expect(await startPage(tapped: AppRoutes.dhikr), AppRoutes.dhikr);
    });

    test('a normal start opens Home', () async {
      expect(await startPage(), AppRoutes.home);
    });

    test('a page named by the home-screen widget stays', () async {
      expect(await startPage(named: AppRoutes.schedule), AppRoutes.schedule);
    });

    test('a first start begins with the splash page', () async {
      expect(
        await startPage(tapped: AppRoutes.schedule, onboardingCompleted: false),
        AppRoutes.splash,
      );
    });
  });

  group('the app', () {
    late Directory tempDir;
    late Surah kahf;
    setUpAll(() async => kahf = await BundledQuran().surah(18));

    setUp(() async {
      tempDir = Directory.systemTemp.createTempSync('launch_route_test');
      Hive.init(tempDir.path);
      await initializeDateFormatting('id_ID', null);
      for (final name in const [
        'settings',
        'prayer_tracker',
        'location_cache',
        'quran_bookmarks',
      ]) {
        await Hive.openBox<dynamic>(name);
      }
      goRouter.go(AppRoutes.splash);
    });

    tearDown(() async {
      await Hive.close();
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    late ProviderContainer container;

    /// As main() does it, up to the first frame.
    Future<void> start(WidgetTester tester) async {
      container = ProviderContainer(
        overrides: [
          surahDetailProvider.overrideWith((ref, number) => Stream.value(kahf)),
          quranAudioProvider.overrideWith((ref) => _SilentAudio()),
        ],
      );
      addTearDown(container.dispose);
      await prepareStartPage(goRouter, container);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const SolatifyApp(),
        ),
      );
    }

    testWidgets('shows Home with its times in the very first frame', (
      tester,
    ) async {
      _phoneAnswers();
      await tester.runAsync(() async {
        await Hive.box<dynamic>('settings').put('onboarding_completed', true);
        await Hive.box<dynamic>('location_cache').put('current', {
          'latitude': 41.01,
          'longitude': 28.98,
          'city': 'Istanbul',
          'country': 'Turkey',
        });
      });

      await start(tester);

      expect(find.byType(SplashScreen), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.textContaining('Istanbul'), findsWidgets);
      expect(find.textContaining('Jakarta'), findsNothing);
      expect(
        // Invisible zeros keep the room for it.
        find.textContaining(RegExp(r'^(?!00:00:00$)\d\d:\d\d:\d\d$')),
        findsOneWidget,
        reason: 'the time left until the next prayer',
      );
      // No page slides or fades in either.
      expect(
        ModalRoute.of(
          tester.element(find.byType(HomeScreen)),
        )!.animation!.isCompleted,
        isTrue,
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });

    group('ended by Android in the background', () {
      Future<void> settle(WidgetTester tester) async {
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 200));
        }
      }

      Future<void> end(WidgetTester tester) async {
        await tester.pumpWidget(const SizedBox());
        container.dispose();
        await tester.pump(const Duration(seconds: 1));
      }

      /// Leaves the app after [use], and starts it again as Android does.
      Future<void> comeBack(
        WidgetTester tester, {
        required Future<void> Function() use,
        String? tapped,
      }) async {
        _phoneAnswers();
        await tester.runAsync(
          () => Hive.box<dynamic>('settings').put('onboarding_completed', true),
        );
        await start(tester);
        await settle(tester);
        await use();
        await settle(tester);

        final kept = await tester.getRestorationData();
        await end(tester);
        goRouter.go(AppRoutes.splash);
        await tester.restoreFrom(kept);
        _phoneAnswers(openedRoute: tapped);
        await start(tester);
        await settle(tester);
      }

      Future<void> read() async {
        goRouter.go(AppRoutes.quran);
        unawaited(goRouter.push(AppRoutes.quranSurah(18, scrollTo: 48)));
      }

      testWidgets('it is at the same verse of the same surah', (tester) async {
        await comeBack(
          tester,
          use: () async {
            await read();
            await settle(tester);
            await tester.drag(
              find.byType(CustomScrollView),
              const Offset(0, -900),
            );
            await settle(tester);
            expect(find.text('Ayat 48 / 110'), findsNothing);
          },
        );
        expect(find.byType(SurahDetailScreen), findsOneWidget);
        final verse = tester
            .widget<Text>(find.textContaining(' / 110'))
            .data!
            .split(' ')[1];
        expect(int.parse(verse), greaterThan(48));
        expect(find.text(verse), findsOneWidget, reason: 'its number is seen');

        goRouter.pop();
        await settle(tester);
        expect(find.byType(QuranHomeScreen), findsOneWidget);
        await end(tester);
      });

      testWidgets('the dhikr counter is still open', (tester) async {
        await comeBack(
          tester,
          use: () async {
            goRouter.go(AppRoutes.dhikr);
            await settle(tester);
            await tester.tap(find.byIcon(Icons.touch_app_outlined));
            // Here the router is the same as before, on the phone it is not.
            final shell = ModalRoute.settingsOf(
              tester.element(find.byType(MainLayoutScreen)),
            );
            expect((shell! as Page).restorationId, 'shell');
          },
        );
        expect(find.byType(DhikrTallyView), findsOneWidget);
        await end(tester);
      });

      testWidgets('a question about yesterday opens the tracker on that day', (
        tester,
      ) async {
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final yesterday = DateTime(now.year, now.month, now.day - 1);
        DateTime shown() => container.read(trackerSelectedDateProvider);
        DateTime log() => container.read(trackerProvider).requireValue.date;
        final asked = notificationRoute(
          notificationPayload(prayerEndsKey('isya'), yesterday),
        );

        await comeBack(tester, use: read, tapped: asked);
        expect(find.byType(TrackerScreen), findsOneWidget);
        expect(shown(), yesterday);
        expect(log(), yesterday);

        // The night in the background ends after the tap.
        container.read(trackerSelectedDateProvider.notifier).catchUp();
        expect(shown(), yesterday);

        // Asked again on the same day, from wherever the user went meanwhile.
        container.read(trackerSelectedDateProvider.notifier).show(today);
        goRouter.go(asked);
        await settle(tester);
        expect(shown(), yesterday);
        expect(log(), yesterday);

        for (final wrong in ['2999-01-01', '2026-13-40', 'x']) {
          goRouter.go(AppRoutes.trackerOn(wrong));
          await settle(tester);
          expect(find.byType(TrackerScreen), findsOneWidget);
          expect(shown(), yesterday, reason: wrong);
        }
        await end(tester);
      });

      testWidgets('the page of a tapped notification counts more', (
        tester,
      ) async {
        await comeBack(tester, use: read, tapped: AppRoutes.dhikr);
        expect(find.byType(SurahDetailScreen), findsNothing);
        expect(find.byType(DhikrScreen), findsOneWidget);
        await end(tester);
      });
    });

    testWidgets('leads new users from the splash page to the introduction', (
      tester,
    ) async {
      _phoneAnswers(openedRoute: AppRoutes.schedule);
      await start(tester);
      expect(find.byType(SplashScreen), findsOneWidget);

      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(OnboardingScreen), findsOneWidget);
      expect(find.byType(SplashScreen), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  });

  test(
    'an iPhone that names the notification late still opens its page',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      IOSFlutterLocalNotificationsPlugin.registerWith();
      String? tapped;
      _phoneAnswers(payload: () => tapped);
      goRouter.go(AppRoutes.splash);

      final container = ProviderContainer(
        overrides: [
          settingsProvider.overrideWith(
            (ref) => _Settings(onboardingCompleted: true),
          ),
        ],
      );
      addTearDown(container.dispose);
      await prepareStartPage(goRouter, container);
      expect(goRouter.routeInformationProvider.value.uri.path, AppRoutes.home);

      tapped = 'subuh';
      await NotificationService().init();
      expect(
        goRouter.routeInformationProvider.value.uri.path,
        notificationRoute('subuh'),
      );
    },
  );

  test('Android keeps the page until the app asks for it', () {
    final activity = File(
      'android/app/src/main/kotlin/com/solatify/app/solatify/MainActivity.kt',
    ).readAsStringSync();
    expect(activity, contains('openedRoute = it'));
    expect(activity, contains('"takeOpenedRoute"'));
    expect(AppRoutes.trackerOn('2026-12-24'), '/tracker?day=2026-12-24');
    expect(activity, contains(r'"$route?day=$day"'));
  });
}

class _SilentAudio extends QuranAudioNotifier {
  _SilentAudio() : super.withoutPlayer(QuranAudioState());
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
