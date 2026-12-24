import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/core/widgets/keyboard_pan.dart';
import 'package:solatify/features/asmaul_husna/presentation/screens/asmaul_husna_screen.dart';
import 'package:solatify/features/duas/presentation/screens/duas_screen.dart';
import 'package:solatify/features/islamic_content/presentation/screens/islamic_content_screen.dart';
import 'package:solatify/features/mosque/data/mosque_local_data_source.dart';
import 'package:solatify/features/mosque/data/mosque_search_utils.dart';
import 'package:solatify/features/mosque/presentation/screens/nearby_mosque_screen.dart';
import 'package:solatify/features/onboarding/presentation/screens/onboarding_screen.dart';
import 'package:solatify/features/prayer_schedule/data/bundled_towns.dart';
import 'package:solatify/features/prayer_schedule/domain/services/town_search.dart';
import 'package:solatify/features/prayer_schedule/presentation/screens/prayer_schedule_screen.dart';
import 'package:solatify/features/prayer_schedule/presentation/town_search_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/manual_location_dialog.dart';
import 'package:solatify/features/quran/data/bundled_quran.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/quran/presentation/screens/quran_home_screen.dart';
import 'package:solatify/features/quran/presentation/screens/surah_detail_screen.dart';
import 'package:solatify/features/settings/presentation/widgets/prayer_offset_dialog.dart';
import 'package:solatify/features/tracker/presentation/screens/tracker_screen.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_fasting_card.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_habit_sheets.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_owed_prayers_card.dart';

/// Everything with a text field, on small phones with the keyboard open: the
/// field and what it is for (a result, or the button to go on) are above the
/// keyboard.
void main() {
  late Directory tempDir;
  late Surah surah;
  late TownSearch towns;

  setUpAll(() async {
    surah = await BundledQuran().surah(1);
    towns = await BundledTowns().load();
  });

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('keyboard_open_test');
    Hive.init(tempDir.path);
    await initializeDateFormatting('id_ID', null);
    for (final name in [
      HiveService.settingsBoxName,
      HiveService.trackerBoxName,
      HiveService.locationBoxName,
      HiveService.quranBookmarksBoxName,
    ]) {
      await Hive.openBox<dynamic>(name);
    }
    await const MosqueLocalDataSource().saveLastResult(
      latitude: -6.2088,
      longitude: 106.8456,
      mosques: [
        for (var i = 1; i <= 6; i++)
          MosqueItem(
            id: '$i',
            name: 'Masjid Nomor $i',
            address: 'Jalan $i',
            latitude: -6.2088,
            longitude: 106.8456 + i / 1000,
            distanceInMeters: 0,
            sourceType: 'mosque',
          ),
      ],
    );
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  for (final (size, keyboard) in [
    (const Size(360, 592), 260.0),
    (const Size(320, 520), 240.0),
    // Held sideways: 87 pixels are left.
    (const Size(740, 330), 243.0),
  ]) {
    for (final textScale in [1.0, 1.5]) {
      group('${size.width.round()} px, text x$textScale:', () {
        final sideways = size.width > size.height;
        double bottom(WidgetTester tester) =>
            size.height - tester.view.viewInsets.bottom;

        Future<void> settle(WidgetTester tester) async {
          for (var i = 0; i < 10; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        }

        // As in the app: pages and sheets are inside the frame with the tabs,
        // which ends above the keyboard, and dialogs are on top of it.
        Future<void> show(WidgetTester tester, Widget home) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = textScale;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                surahDetailProvider.overrideWith(
                  (ref, number) => Stream.value(surah),
                ),
                townSearchProvider.overrideWith((ref) => towns),
              ],
              child: MaterialApp(
                locale: const Locale('id'),
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: const [
                  AppLocalizations.delegate,
                  GlobalMaterialLocalizations.delegate,
                  GlobalWidgetsLocalizations.delegate,
                  GlobalCupertinoLocalizations.delegate,
                ],
                theme: AppTheme.lightTheme,
                builder: (_, child) => KeyboardPan(child: child!),
                home: Scaffold(
                  body: Navigator(
                    onGenerateRoute: (_) =>
                        MaterialPageRoute<void>(builder: (_) => home),
                  ),
                ),
              ),
            ),
          );
          await settle(tester);
        }

        Future<void> showOver(
          WidgetTester tester,
          void Function(BuildContext context) open,
        ) async {
          await show(
            tester,
            Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => open(context),
                  child: const Text('open'),
                ),
              ),
            ),
          );
          await tester.tap(find.text('open'));
          await settle(tester);
        }

        void expectInView(WidgetTester tester, Finder finder) {
          expect(finder.hitTestable(), findsWidgets);
          final box = tester.getRect(finder.hitTestable().first);
          expect(
            box.bottom,
            lessThanOrEqualTo(bottom(tester)),
            reason: '$finder',
          );
          expect(box.top, greaterThanOrEqualTo(0), reason: '$finder');
        }

        // Sideways there is only room for the field: what follows it comes in
        // view when the key of the keyboard has closed it.
        Future<void> seeWhatFollows(WidgetTester tester) async {
          if (!sideways) return;
          tester.view.viewInsets = FakeViewPadding.zero;
          await settle(tester);
        }

        Future<void> type(
          WidgetTester tester,
          String text, {
          int field = 0,
        }) async {
          tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
          await tester.showKeyboard(find.byType(TextField).at(field));
          await settle(tester);
          await tester.enterText(find.byType(TextField).at(field), text);
          await settle(tester);
          Finder inField(Finder part) => find.descendant(
            of: find.byType(TextField).at(field),
            matching: part,
          );
          // Sideways the help below a field may be out of view with large
          // text, but never what is typed.
          expectInView(
            tester,
            sideways && textScale > 1
                ? inField(find.byType(EditableText))
                : find.byType(TextField).at(field),
          );
          // The room of a long hint does not stay behind the typed text.
          final icon = inField(
            find.byWidgetPredicate(
              (widget) =>
                  widget is Icon &&
                  (widget.icon == Icons.search ||
                      widget.icon == Icons.search_rounded),
            ),
          );
          if (icon.evaluate().isNotEmpty) {
            expect(
              tester.getCenter(inField(find.byType(EditableText))).dy,
              moreOrLessEquals(tester.getCenter(icon).dy, epsilon: 2),
            );
          }
          expect(tester.takeException(), isNull);
        }

        testWidgets('a new habit', (tester) async {
          final added = <(String, int?, String)>[];
          await showOver(
            tester,
            (context) => showTrackerAddHabitSheet(
              context,
              customHabits: const [],
              onAddHabit: (name, target, unit) =>
                  added.add((name, target, unit)),
            ),
          );
          // With only the button of the keyboard, field after field.
          await type(tester, 'Istigfar');
          for (final text in ['100', 'lembar']) {
            await tester.testTextInput.receiveAction(TextInputAction.next);
            await settle(tester);
            expect(added, isEmpty);
            tester.testTextInput.enterText(text);
            await settle(tester);
            final field = find.widgetWithText(TextField, text);
            expect(tester.widget<TextField>(field).controller!.text, text);
            expectInView(tester, field);
          }
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await settle(tester);
          expect(added, [('Istigfar', 100, 'lembar')]);
          expect(find.text('Simpan Habit'), findsNothing);
          expect(tester.takeException(), isNull);
        });

        testWidgets('a city', (tester) async {
          await showOver(tester, showManualLocationDialog);
          await type(tester, 'bandung');
          await seeWhatFollows(tester);
          expectInView(tester, find.text('Bandung'));
          await tester.tap(find.byTooltip('Batal'));
          await settle(tester);
          expect(find.byType(TextField), findsNothing);
        });

        testWidgets('a city from the prayer schedule', (tester) async {
          await show(tester, const PrayerScheduleScreen());
          await tester.tap(find.byTooltip('Ubah Lokasi'));
          await settle(tester);
          await type(tester, 'bandung');
          await seeWhatFollows(tester);
          expectInView(tester, find.text('Bandung'));
        });

        testWidgets('mosques', (tester) async {
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            const MethodChannel('flutter.baseflow.com/geolocator'),
            (call) async => switch (call.method) {
              'isLocationServiceEnabled' => false,
              'checkPermission' || 'requestPermission' => 0,
              _ => null,
            },
          );
          await show(tester, const NearbyMosqueScreen());
          for (var i = 0; i < 5; i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 40)),
            );
            await settle(tester);
          }
          final page = find.byType(CustomScrollView);
          while (find.byType(TextField).evaluate().isEmpty) {
            await tester.drag(page, const Offset(0, -100));
            await tester.pump();
          }
          await type(tester, 'nomor');
          await seeWhatFollows(tester);
          expectInView(tester, find.text('Masjid Nomor 1'));
          await type(tester, 'nomor 4');
          await seeWhatFollows(tester);
          expectInView(tester, find.text('Masjid Nomor 4'));
        });

        testWidgets('duas', (tester) async {
          await show(tester, const DuasScreen());
          await type(tester, 'sebelum tidur');
          await seeWhatFollows(tester);
          expect(
            tester.getTopLeft(find.text('Doa Sebelum Tidur')).dy,
            lessThan(bottom(tester) - 20),
          );
          await type(tester, 'xyzxyz');
          await seeWhatFollows(tester);
          await tester.ensureVisible(find.text('Reset filter'));
          await settle(tester);
          expectInView(tester, find.text('Reset filter'));
        });

        testWidgets('the 99 names', (tester) async {
          await show(tester, const AsmaulHusnaScreen());
          await type(tester, 'xyzxyz');
          await seeWhatFollows(tester);
          await tester.ensureVisible(find.text('Hapus pencarian'));
          await settle(tester);
          expectInView(tester, find.text('Hapus pencarian'));
        });

        testWidgets("the Qur'an", (tester) async {
          await show(tester, const QuranHomeScreen());
          await type(tester, 'yasin');
        });

        testWidgets('Islamic content', (tester) async {
          await show(tester, const IslamicContentScreen());
          await type(tester, 'sebelum tidur');
          await seeWhatFollows(tester);
          expect(
            tester.getTopLeft(find.text('Doa Sebelum Tidur')).dy,
            lessThan(bottom(tester) - 20),
          );
        });

        testWidgets('the correction of a prayer time', (tester) async {
          final day = DateTime(2026, 12, 22);
          await showOver(
            tester,
            (context) => showPrayerOffsetDialog(
              context: context,
              title: 'Koreksi Subuh',
              prayerKey: 'subuh',
              initialOffset: 0,
              standardTimes: {
                'subuh': day.add(const Duration(hours: 4)),
                'dzuhur': day.add(const Duration(hours: 12)),
              },
            ),
          );
          await type(tester, '5');
          await seeWhatFollows(tester);
          expectInView(tester, find.text('Simpan'));
        });

        testWidgets('the number of a verse', (tester) async {
          await show(tester, const SurahDetailScreen(surahId: 1));
          await tester.tap(find.text('Ayat 1 / 7'));
          await settle(tester);
          await type(tester, '3');
          await seeWhatFollows(tester);
          expectInView(tester, find.text('Buka'));
        });

        testWidgets('the verses to repeat', (tester) async {
          await show(tester, const SurahDetailScreen(surahId: 1));
          await tester.tap(find.text('Aa'));
          await settle(tester);
          final repeat = find.text('Ulangi ayat');
          await tester.ensureVisible(repeat);
          await tester.tap(repeat);
          await settle(tester);
          await type(tester, '3');
          await seeWhatFollows(tester);
          expectInView(tester, find.text('Putar'));
        });

        testWidgets('the sleep timer', (tester) async {
          await show(tester, const SurahDetailScreen(surahId: 1));
          await tester.tap(find.text('Aa'));
          await settle(tester);
          final timer = find.text('Timer tidur');
          await tester.ensureVisible(timer);
          await tester.tap(timer);
          await settle(tester);
          await type(tester, '20');
          await seeWhatFollows(tester);
          expectInView(tester, find.text('Mulai'));
        });

        Future<void> openNumbers(WidgetTester tester, Type card) async {
          await show(tester, const TrackerScreen());
          final change = find.descendant(
            of: find.byType(card),
            matching: find.text('Ubah jumlah'),
          );
          await tester.scrollUntilVisible(
            change,
            300,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.ensureVisible(change);
          await settle(tester);
          await tester.tap(change);
          await settle(tester);
        }

        testWidgets('fasts to make up', (tester) async {
          await openNumbers(tester, TrackerFastingCard);
          await type(tester, '3');
          await seeWhatFollows(tester);
          expectInView(tester, find.text('Simpan'));
        });

        testWidgets('prayers to make up', (tester) async {
          await openNumbers(tester, TrackerOwedPrayersCard);
          await type(tester, '3');
          for (var field = 1; field < 5; field++) {
            await tester.testTextInput.receiveAction(TextInputAction.next);
            await settle(tester);
            tester.testTextInput.enterText('$field');
            await settle(tester);
            expectInView(tester, find.widgetWithText(TextField, '$field').last);
          }
          await seeWhatFollows(tester);
          final save = find.text('Simpan');
          await tester.ensureVisible(save);
          await settle(tester);
          expectInView(tester, save);
        });
      });
    }
  }

  testWidgets('a city chosen by hand goes on with the first start', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [townSearchProvider.overrideWith((ref) => towns)],
        child: const MaterialApp(home: OnboardingScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilledButton).first);
    await tester.pumpAndSettle();
    final manual = find.text('Pilih Kota Manual (Offline)');
    await tester.ensureVisible(manual);
    await tester.tap(manual);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(manual, findsOneWidget, reason: 'closed without a city');

    await tester.tap(manual);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'bandung');
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('Bandung').first);
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();
    expect(manual.hitTestable(), findsNothing);
  });
}
