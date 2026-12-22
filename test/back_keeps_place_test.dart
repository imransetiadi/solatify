import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/navigation/app_routes.dart';
import 'package:solatify/core/navigation/router.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/features/islamic_content/presentation/screens/islamic_content_screen.dart';
import 'package:solatify/features/settings/presentation/screens/settings_screen.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('back_keeps_place_test');
    Hive.init(tempDir.path);
    await initializeDateFormatting('id_ID', null);
    await initializeDateFormatting('en_US', null);
    final settings = await Hive.openBox<dynamic>(HiveService.settingsBoxName);
    await settings.put('language', 'id');
    await Hive.openBox<dynamic>(HiveService.trackerBoxName);
    await Hive.openBox<dynamic>(HiveService.locationBoxName);
  });

  tearDown(() async {
    await Hive.close();
    tempDir.deleteSync(recursive: true);
  });

  Future<void> openAt(WidgetTester tester, String path) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    goRouter.go(path);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp.router(
          theme: AppTheme.lightTheme,
          routerConfig: goRouter,
        ),
      ),
    );
    await _settle(tester);
  }

  double offsetOf(WidgetTester tester, Type screen) => tester
      .state<ScrollableState>(
        find
            .descendant(
              of: find.byType(screen, skipOffstage: false),
              matching: find.byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
                skipOffstage: false,
              ),
              skipOffstage: false,
            )
            .first,
      )
      .position
      .pixels;

  String location() => goRouter.routerDelegate.currentConfiguration.uri.path;

  for (final (name, parent, child, screen) in [
    (
      'the content menu',
      AppRoutes.islamicContent,
      AppRoutes.dhikr,
      IslamicContentScreen,
    ),
    ('settings', AppRoutes.settings, AppRoutes.privacy, SettingsScreen),
  ]) {
    for (final way in ['back of the phone', 'arrow of the page']) {
      testWidgets('$name stays where it was: $way', (tester) async {
        await openAt(tester, parent);
        await tester.drag(find.byType(screen), const Offset(0, -250));
        await _settle(tester);
        final before = offsetOf(tester, screen);
        expect(before, greaterThan(100));

        tester.element(find.byType(screen)).go(child);
        await _settle(tester);
        expect(location(), child);
        expect(find.byType(screen), findsNothing);

        if (way == 'back of the phone') {
          await tester.binding.handlePopRoute();
        } else {
          await tester.tap(find.byIcon(Icons.arrow_back));
        }
        await _settle(tester);
        expect(location(), parent);
        expect(offsetOf(tester, screen), before);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('$child opened from elsewhere goes back to $name', (
      tester,
    ) async {
      // As a notification or a button on Home does.
      await openAt(tester, child);
      expect(location(), child);
      await tester.binding.handlePopRoute();
      await _settle(tester);
      expect(location(), parent);
      expect(find.byType(screen), findsOneWidget);
    });
  }

  testWidgets('the chosen day stays when coming back from the month table', (
    tester,
  ) async {
    await openAt(tester, AppRoutes.schedule);
    // Two days ahead: tomorrow here may be today in the city of the app.
    final other = DateTime.now().add(const Duration(days: 2));
    await tester.tap(find.text('${other.day}').first);
    await _settle(tester);
    // Shown only while another day than today is chosen.
    expect(find.text('Hari ini'), findsOneWidget);

    await tester.tap(find.byTooltip('Jadwal sebulan'));
    await _settle(tester);
    expect(location(), AppRoutes.monthSchedule);

    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(location(), AppRoutes.schedule);
    expect(find.text('Hari ini'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('every page still opens at its address', (tester) async {
    await openAt(tester, AppRoutes.islamicContent);
    for (final path in [
      AppRoutes.monthSchedule,
      AppRoutes.asmaulHusna,
      AppRoutes.duas,
      AppRoutes.hijriCalendar,
      AppRoutes.islamicTips,
      AppRoutes.dhikr,
      AppRoutes.prayerGuide,
      AppRoutes.notificationHealth,
      AppRoutes.privacy,
      AppRoutes.adhanRecordings,
    ]) {
      goRouter.go(path);
      await _settle(tester);
      expect(location(), path);
      expect(tester.takeException(), isNull, reason: path);
    }
  });
}

/// Pages load files in the background and some have endless animations, so
/// waiting until nothing moves would not end.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}
