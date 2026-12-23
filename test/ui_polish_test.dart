import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/core/widgets/solatify_screen_scaffold.dart';
import 'package:solatify/features/dhikr/presentation/screens/dhikr_screen.dart';
import 'package:solatify/features/mosque/presentation/screens/nearby_mosque_screen.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/prayer_times_state_entity.dart';
import 'package:solatify/features/prayer_schedule/presentation/prayer_times_provider.dart';
import 'package:solatify/features/qibla/presentation/screens/qibla_screen.dart';
import 'package:solatify/features/quran/presentation/screens/quran_home_screen.dart';
import 'package:solatify/features/tracker/presentation/screens/tracker_screen.dart';

Widget _app(Widget home, {ThemeData? theme, DateTime? ashar}) => ProviderScope(
  overrides: [
    if (ashar != null)
      prayerTimesProvider.overrideWith(
        (ref) =>
            PrayerTimesNotifier(
                ref,
                ref.read(calculatePrayerTimesUseCaseProvider),
              )
              ..state = PrayerTimesStateEntity(
                todayTimes: {'ashar': ashar},
                tomorrowTimes: const {},
              ),
      ),
  ],
  child: MaterialApp(
    theme: theme ?? AppTheme.lightTheme,
    locale: const Locale('id'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: home,
  ),
);

void main() {
  setUp(
    () =>
        Hive.openBox<dynamic>(HiveService.trackerBoxName, bytes: Uint8List(0)),
  );
  tearDown(Hive.close);

  for (final (name, screen) in <(String, Widget)>[
    ('Qibla', const QiblaScreen()),
    ('Tracker', const TrackerScreen()),
    ('Mosques', const NearbyMosqueScreen()),
    ('Quran', const QuranHomeScreen()),
  ]) {
    testWidgets('$name: the top bar has the colour of the page', (
      tester,
    ) async {
      for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
        await tester.pumpWidget(_app(screen, theme: theme));
        await tester.pump(const Duration(seconds: 1));
        expect(
          tester.widget<AppBar>(find.byType(AppBar).first).backgroundColor,
          theme.scaffoldBackgroundColor,
        );
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 30));
    });
  }

  testWidgets('a long title is shown whole on a narrow phone', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const title = 'Panduan Salat Lengkap dan Bacaannya';
    await tester.pumpWidget(
      _app(
        SolatifyScreenScaffold(
          title: title,
          backRoute: '/',
          actions: [IconButton(onPressed: () {}, icon: const Icon(Icons.info))],
          child: const SizedBox(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final paragraph = tester.renderObject<RenderBox>(find.text(title));
    final shown = tester.getRect(find.text(title));
    expect(shown.width, lessThan(paragraph.size.width));
    expect(shown.left, greaterThanOrEqualTo(48));
    expect(shown.right, lessThanOrEqualTo(320 - 48));
  });

  for (final (name, offset, evening) in [
    ('before Ashar the morning dhikr', const Duration(hours: 1), false),
    ('from Ashar on the evening dhikr', const Duration(hours: -1), true),
  ]) {
    testWidgets('$name opens first', (tester) async {
      await tester.pumpWidget(
        _app(const DhikrScreen(), ashar: DateTime.now().add(offset)),
      );
      await tester.pumpAndSettle();
      final tabs = DefaultTabController.of(tester.element(find.byType(TabBar)));
      expect(tabs.index, evening ? 1 : 0);
    });
  }
}
