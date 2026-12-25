import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/navigation/app_routes.dart';
import 'package:solatify/core/navigation/router.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_date_selector.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_prayer_checklist.dart';
import 'package:solatify/main.dart';

import 'support/cut_texts.dart';

/// Who has just ticked a prayer and at once wants to say that it was made up
/// found the last choice of the sheet under the message with "Undo".
void main() {
  setUpAll(loadPhoneFonts);

  setUp(() async {
    await initializeDateFormatting();
    for (final name in [
      'settings',
      'prayer_tracker',
      'location_cache',
      'quran_surah_details',
      'quran_bookmarks',
    ]) {
      await Hive.openBox<dynamic>(name, bytes: Uint8List(0));
    }
    await Hive.box<dynamic>('settings').put('onboarding_completed', true);
  });

  tearDown(Hive.close);

  for (final hearsTheScreen in [false, true]) {
    testWidgets('every status can be chosen right after the tick'
        '${hearsTheScreen ? ', with a screen reader' : ''}', (tester) async {
      final messenger = tester.binding.defaultBinaryMessenger;
      for (final name in [
        'solatify/android_prayer_alarms',
        'dexterous.com/flutter/local_notifications',
      ]) {
        final channel = MethodChannel(name);
        messenger.setMockMethodCallHandler(channel, (_) async => null);
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      }
      // The message then stays until it is used or closed.
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(accessibleNavigation: hearsTheScreen);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Future<void> wait() async {
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 200));
        }
      }

      goRouter.go(AppRoutes.tracker);
      addTearDown(() => goRouter.go(AppRoutes.splash));
      await tester.pumpWidget(const ProviderScope(child: SolatifyApp()));
      await wait();

      // Of yesterday, so that it can be ticked at any time of the day.
      await tester.tap(
        find.descendant(
          of: find.byType(TrackerDateSelector),
          matching: find.text('Kemarin'),
        ),
      );
      await wait();
      await tester.tap(
        find.descendant(
          of: find.byType(TrackerPrayerChecklist),
          matching: find.text('Subuh'),
        ),
      );
      await wait();
      expect(find.text('Subuh ditandai selesai'), findsOneWidget);

      await tester.tap(find.byTooltip('Ubah status Subuh (Tepat Waktu)'));
      await wait();
      expect(find.text('Subuh ditandai selesai'), findsNothing);

      await tester.tap(find.text('Qadha').hitTestable());
      await wait();
      expect(find.byTooltip('Ubah status Subuh (Qadha)'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  }
}
