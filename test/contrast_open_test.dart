import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/database/hive_constants.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/features/asmaul_husna/presentation/screens/asmaul_husna_screen.dart';
import 'package:solatify/features/dhikr/presentation/screens/dhikr_screen.dart';
import 'package:solatify/features/duas/presentation/screens/duas_screen.dart';
import 'package:solatify/features/islamic_content/presentation/screens/islamic_content_screen.dart';
import 'package:solatify/features/mosque/data/mosque_local_data_source.dart';
import 'package:solatify/features/mosque/data/mosque_search_utils.dart';
import 'package:solatify/features/mosque/presentation/screens/nearby_mosque_screen.dart';
import 'package:solatify/features/prayer_schedule/data/bundled_towns.dart';
import 'package:solatify/features/prayer_schedule/domain/services/town_search.dart';
import 'package:solatify/features/prayer_schedule/presentation/town_search_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/manual_location_dialog.dart';
import 'package:solatify/features/quran/data/bundled_quran.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/quran/presentation/screens/surah_detail_screen.dart';
import 'package:solatify/features/quran/presentation/widgets/sajdah_label.dart';
import 'package:solatify/features/settings/presentation/screens/settings_screen.dart';
import 'package:solatify/features/settings/presentation/widgets/prayer_offset_dialog.dart';
import 'package:solatify/features/tracker/domain/entities/excused_days.dart';
import 'package:solatify/features/tracker/domain/services/day_key.dart';
import 'package:solatify/features/tracker/presentation/providers/excused_days_provider.dart';
import 'package:solatify/features/tracker/presentation/providers/tracker_provider.dart';
import 'package:solatify/features/tracker/presentation/screens/tracker_screen.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_excused_day.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_fasting_card.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_habit_sheets.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_heatmap_card.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_owed_prayers_card.dart';

import 'support/contrast.dart';
import 'support/spoken.dart';

/// The reader, the mosques that were found, and all that opens over a page:
/// every text stands out from what is behind it, in both themes.
void main() {
  late Surah surah;
  late TownSearch towns;

  setUpAll(() async {
    surah = await BundledQuran().surah(1);
    towns = await BundledTowns().load();
  });

  setUp(() async {
    await initializeDateFormatting('id_ID', null);
    for (final name in [
      HiveService.settingsBoxName,
      HiveService.trackerBoxName,
      HiveService.locationBoxName,
      HiveService.quranBookmarksBoxName,
      HiveConstants.mosqueCacheBox,
    ]) {
      await Hive.openBox<dynamic>(name, bytes: Uint8List(0));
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
  });

  for (final (themeName, theme) in [
    ('light', AppTheme.lightTheme),
    ('dark', AppTheme.darkTheme),
  ]) {
    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> show(WidgetTester tester, Widget home) async {
      // Tall, so that nothing has to be scrolled to.
      tester.view.physicalSize = const Size(400, 4600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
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
            theme: theme,
            home: home,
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

    Future<void> tap(WidgetTester tester, Finder finder) async {
      await tester.tap(finder.first);
      await settle(tester);
    }

    Future<void> check(WidgetTester tester, {Type? within}) async {
      final part = within == null ? null : find.byType(within);
      if (part != null) expect(part, findsOneWidget);
      expect(await faintTexts(tester, within: part), isEmpty);
      expect(spokenFaults(tester), isEmpty);
      expect(tester.takeException(), isNull);
    }

    group('$themeName:', () {
      testWidgets('the reader', (tester) async {
        final box = Hive.box<dynamic>(HiveService.quranBookmarksBoxName);
        await box.put('last_read', {
          'surah': 1,
          'verse': 3,
          'surahName': 'Al-Fatihah',
        });
        await show(tester, const SurahDetailScreen(surahId: 1));
        await tap(tester, find.byTooltip('Simpan Ayat'));
        await check(tester);
        await tap(tester, find.text('Aa'));
        await check(tester, within: BottomSheet);
        await tap(tester, find.text('Ulangi ayat'));
        await check(tester, within: AlertDialog);
        await tap(tester, find.text('Batal'));
        await tap(tester, find.text('Aa'));
        final timer = find.text('Timer tidur');
        await tester.ensureVisible(timer);
        await tap(tester, timer);
        await check(tester, within: AlertDialog);
      });

      testWidgets('go to a verse', (tester) async {
        await show(tester, const SurahDetailScreen(surahId: 1));
        await tap(tester, find.text('Ayat 1 / 7'));
        await check(tester, within: AlertDialog);
        await tester.enterText(find.byType(TextField), '99');
        await settle(tester);
        await check(tester, within: AlertDialog);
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
        expect(find.text('Masjid Nomor 1'), findsOneWidget);
        await check(tester);
      });

      for (final row in [
        'Metode Perhitungan',
        'Perhitungan Ashar',
        'Aturan Lintang Tinggi',
        'Kalender Hijriah',
        'Penyesuaian Tanggal Hijriah',
        'Bahasa',
        'Tema Aplikasi',
        'Ukuran Tulisan Arab',
      ]) {
        testWidgets('settings: $row', (tester) async {
          await show(tester, const SettingsScreen());
          await tap(tester, find.text(row));
          expect(find.byType(BottomSheet), findsOneWidget);
          await check(tester, within: BottomSheet);
        });
      }

      testWidgets('the correction of a prayer time', (tester) async {
        final day = DateTime(2026, 12, 22);
        await showOver(
          tester,
          (context) => showPrayerOffsetDialog(
            context: context,
            title: 'Koreksi Subuh',
            prayerKey: 'subuh',
            initialOffset: 3,
            standardTimes: {
              'subuh': day.add(const Duration(hours: 4)),
              'dzuhur': day.add(const Duration(hours: 12)),
            },
          ),
        );
        await check(tester, within: AlertDialog);
        await check(tester, within: Dialog);
      });

      testWidgets('cities', (tester) async {
        await showOver(tester, showManualLocationDialog);
        await check(tester, within: Dialog);
        await tester.enterText(find.byType(TextField), 'xyzxyz');
        await settle(tester);
        await check(tester, within: Dialog);
      });

      testWidgets('habits', (tester) async {
        await showOver(
          tester,
          (context) => showTrackerAddHabitSheet(
            context,
            customHabits: const ['Istigfar'],
            onAddHabit: (_, _, _) {},
          ),
        );
        await tester.enterText(find.byType(TextField).first, 'Istigfar');
        await settle(tester);
        await check(tester, within: BottomSheet);
      });

      testWidgets('habits to manage', (tester) async {
        await showOver(
          tester,
          (context) => showTrackerManageHabitSheet(
            context,
            customHabits: const ['Istigfar'],
            onRenameHabit: (_, _) {},
            onDeleteHabit: (_) {},
          ),
        );
        await check(tester, within: BottomSheet);
        await tap(tester, find.byTooltip('Hapus Istigfar'));
        await check(tester, within: AlertDialog);
        await tap(tester, find.text('Batal'));
        await tap(tester, find.byTooltip('Ubah nama Istigfar'));
        await check(tester, within: BottomSheet);
      });

      testWidgets('a goal for the counter', (tester) async {
        await show(tester, const DhikrScreen(startTab: DhikrTab.tally));
        await tap(tester, find.text('Lainnya...'));
        await check(tester, within: AlertDialog);
      });

      testWidgets('a verse of prostration', (tester) async {
        await show(tester, const Scaffold(body: SajdahLabel()));
        await tap(tester, find.text('Ayat sajdah'));
        await check(tester, within: AlertDialog);
      });

      testWidgets('data to restore', (tester) async {
        await show(tester, const SettingsScreen());
        await tap(tester, find.text('Pulihkan dari file'));
        await check(tester, within: AlertDialog);
      });

      testWidgets('the corrections of the times', (tester) async {
        await Hive.box<dynamic>(
          HiveService.settingsBoxName,
        ).put('prayer_offsets', {'subuh': 3});
        await show(tester, const SettingsScreen());
        await tap(tester, find.text('Koreksi Waktu Salat'));
        await check(tester, within: BottomSheet);
      });

      testWidgets('all corrections to reset', (tester) async {
        await Hive.box<dynamic>(
          HiveService.settingsBoxName,
        ).put('prayer_offsets', {'subuh': 3});
        await show(tester, const SettingsScreen());
        await tap(tester, find.text('Kembalikan semua koreksi'));
        await check(tester, within: AlertDialog);
      });

      testWidgets('tracker', (tester) async {
        // Off until someone wants it.
        await Hive.box<dynamic>(HiveService.settingsBoxName).put(
          ExcusedDaysNotifier.storageKey,
          const ExcusedDays(enabled: true).toJson(),
        );
        await Hive.box<dynamic>(HiveService.settingsBoxName).putAll({
          CustomHabitNotifier.storageKey: ['Istigfar'],
          CustomHabitTargetNotifier.storageKey: {
            'Istigfar': {'target': 100, 'unit': 'kali'},
          },
        });
        final old = DateTime.now().subtract(const Duration(days: 40));
        await Hive.box<dynamic>(HiveService.trackerBoxName).put(dayKey(old), {
          'date': old.toIso8601String(),
          'prayers': {'subuh': true, 'dzuhur': true, 'ashar': true},
        });
        await show(tester, const TrackerScreen());
        // A month before the last 14 days, with days to come in it or not.
        await tap(tester, find.byIcon(Icons.chevron_left_rounded));
        await check(tester);
        await tap(tester, find.byIcon(Icons.chevron_left_rounded));
        await check(tester);
        Finder change(Type card) => find.descendant(
          of: find.byType(card),
          matching: find.text('Ubah jumlah'),
        );
        for (final (finder, opens) in [
          (find.byType(TrackerExcusedButton), BottomSheet),
          (change(TrackerFastingCard), AlertDialog),
          (change(TrackerOwedPrayersCard), BottomSheet),
          (
            find.descendant(
              of: find.byType(TrackerHeatmapCard),
              matching: find.text('0%'),
            ),
            BottomSheet,
          ),
        ]) {
          await tap(tester, finder);
          await check(tester, within: opens);
          tester.state<NavigatorState>(find.byType(Navigator).first).pop();
          await settle(tester);
        }

        // Ticked off, with the message at the bottom that can undo it.
        await tap(tester, find.text('Subuh'));
        expect(find.text('Urungkan'), findsOneWidget);
        await check(tester);
      });

      for (final (name, page, open) in <(String, Widget Function(), String)>[
        ('duas', () => const DuasScreen(), 'Doa Sebelum Makan'),
        ('99 names', () => const AsmaulHusnaScreen(), '1. Ar Rahman'),
      ]) {
        testWidgets('$name, opened', (tester) async {
          await show(tester, page());
          await tap(tester, find.text(open));
          await check(tester);
          await tester.enterText(find.byType(TextField), 'xyzxyz');
          await settle(tester);
          await check(tester);
        });
      }

      testWidgets('content found', (tester) async {
        await show(tester, const IslamicContentScreen());
        await tester.enterText(find.byType(TextField), 'sebelum tidur');
        await settle(tester);
        await check(tester);
        await tap(tester, find.text('Doa Sebelum Tidur'));
        await check(tester, within: BottomSheet);
      });
    });
  }
}
