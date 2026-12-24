import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/database/hive_constants.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/today_provider.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/features/home/presentation/screens/home_screen.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'support/cut_texts.dart';
import 'support/painted.dart';

/// The countdown on Home changes every second, for as long as somebody leaves
/// the page open.
void main() {
  late DateTime now;

  setUpAll(() async {
    tz_data.initializeTimeZones();
    await loadPhoneFonts();
  });

  setUp(() async {
    now = tz.TZDateTime(tz.getLocation('Asia/Jakarta'), 2026, 12, 28, 16);
    await initializeDateFormatting('id_ID', null);
    for (final name in [
      HiveConstants.settingsBox,
      HiveConstants.trackerBox,
      HiveConstants.locationBox,
    ]) {
      await Hive.openBox<dynamic>(name, bytes: Uint8List(0));
    }
  });

  tearDown(Hive.close);

  Future<void> second(WidgetTester tester) async {
    now = now.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  }

  /// What the countdown shows, beside the zeros that keep its room.
  Duration shown(WidgetTester tester) {
    final digits = RegExp(r'^(\d\d):(\d\d):(\d\d)$');
    final time = tester
        .widgetList<Text>(find.byType(Text))
        .map((text) => digits.firstMatch(text.data ?? ''))
        .nonNulls
        .singleWhere((match) => match[0] != '00:00:00');
    return Duration(
      hours: int.parse(time[1]!),
      minutes: int.parse(time[2]!),
      seconds: int.parse(time[3]!),
    );
  }

  for (final (width, textScale) in [(360.0, 1.0), (320.0, 1.5)]) {
    testWidgets('only its digits are painted each second, '
        '$width wide, text $textScale', (tester) async {
      tester.view.physicalSize = Size(width, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [clockProvider.overrideWithValue(() => now)],
          child: MaterialApp(
            theme: phoneTheme(AppTheme.lightTheme),
            locale: const Locale('id'),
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
            home: const HomeScreen(),
          ),
        ),
      );
      // The schedule comes, and the messages about it.
      for (var i = 0; i < 4; i++) {
        await second(tester);
      }
      final before = shown(tester);

      final painted = await paintedDuring(() => second(tester));

      expect(before - shown(tester), const Duration(seconds: 1));
      expect(painted, hasLength(lessThan(5)), reason: '$painted');
      expect(painted, contains(RenderParagraph));
    });
  }
}
