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
import 'package:solatify/core/theme/arabic_font.dart';
import 'package:solatify/core/theme/arabic_text_size.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/core/widgets/arabic_text_block.dart';
import 'package:solatify/features/asmaul_husna/presentation/screens/asmaul_husna_screen.dart';
import 'package:solatify/features/dhikr/presentation/screens/dhikr_screen.dart';
import 'package:solatify/features/duas/presentation/screens/duas_screen.dart';
import 'package:solatify/features/prayer_guide/presentation/screens/prayer_guide_screen.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/settings/presentation/screens/settings_screen.dart';
import 'package:solatify/features/settings/presentation/widgets/backup_section.dart';

void main() {
  late Directory dir;

  Box<dynamic> settings() => Hive.box<dynamic>(HiveService.settingsBoxName);

  // The letters are as wide as in the app, so lines break as they do there.
  setUpAll(() async {
    final font = await File(
      'assets/fonts/AmiriQuran-Regular.ttf',
    ).readAsBytes();
    await (FontLoader(
      arabicFontFamily,
    )..addFont(Future.value(ByteData.sublistView(font)))).load();
  });

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('arabic_text_size');
    Hive.init(dir.path);
    await initializeDateFormatting('id_ID', null);
    for (final name in [
      HiveService.settingsBoxName,
      HiveService.trackerBoxName,
      HiveService.locationBoxName,
    ]) {
      await Hive.openBox<dynamic>(name);
    }
  });

  tearDown(() async {
    await Hive.close();
    dir.deleteSync(recursive: true);
  });

  ProviderContainer container() {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    return c;
  }

  group('the setting', () {
    test('starts at 24, is kept and stays within the slider', () async {
      final first = container();
      expect(first.read(arabicTextSizeProvider), 24);
      await first.read(arabicTextSizeProvider.notifier).set(34);
      expect(container().read(arabicTextSizeProvider), 34);
      await first.read(arabicTextSizeProvider.notifier).set(400);
      expect(first.read(arabicTextSizeProvider), 40);
      await first.read(arabicTextSizeProvider.notifier).set(1);
      expect(first.read(arabicTextSizeProvider), 24);
    });

    test('ignores a stored value that is not a size', () async {
      for (final (stored, size) in [
        ('large', 24.0),
        (double.nan, 24.0),
        (-3, 24.0),
        (32, 32.0),
        (99, 40.0),
      ]) {
        await settings().put(ArabicTextSizeNotifier.storageKey, stored);
        expect(
          container().read(arabicTextSizeProvider),
          size,
          reason: '$stored',
        );
      }
    });

    test('is apart from the size in the Qur\'an reader', () async {
      final c = container();
      await c.read(arabicTextSizeProvider.notifier).set(40);
      expect(c.read(quranReaderPreferencesProvider).arabicFontSize, 30);
      await c
          .read(quranReaderPreferencesProvider.notifier)
          .updateArabicFontSize(26);
      expect(c.read(arabicTextSizeProvider), 40);
    });

    test('is read again after a backup is restored', () async {
      final c = container();
      expect(c.read(arabicTextSizeProvider), 24);
      await settings().put(ArabicTextSizeNotifier.storageKey, 36);
      refreshRestoredData(c.invalidate);
      expect(c.read(arabicTextSizeProvider), 36);
    });
  });

  Future<void> show(
    WidgetTester tester,
    Widget page, {
    double? size,
    double textScale = 1,
    Size screen = const Size(360, 800),
  }) async {
    if (size != null) {
      await tester.runAsync(
        () => settings().put(ArabicTextSizeNotifier.storageKey, size),
      );
    }
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('id'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: page,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  /// Sizes of the Arabic on the page now.
  Set<double?> arabicSizes(WidgetTester tester) => {
    for (final text in tester.widgetList<Text>(find.byType(Text)))
      if (text.style?.fontFamily == arabicFontFamily) text.style!.fontSize,
  };

  final pages = <String, (Widget Function(), double)>{
    'dhikr': (() => const DhikrScreen(startTab: DhikrTab.morning), 0),
    'prayer guide': (() => const PrayerGuideScreen(), 0),
    // Short names, always 4 larger.
    '99 names': (() => const AsmaulHusnaScreen(), 4),
  };

  for (final MapEntry(key: name, value: (page, extra)) in pages.entries) {
    testWidgets('$name: as before without a choice, then as chosen', (
      tester,
    ) async {
      await show(tester, page());
      expect(arabicSizes(tester), {24 + extra});
      await tester.pumpWidget(const SizedBox());
      await show(tester, page(), size: 38);
      expect(arabicSizes(tester), {38 + extra});
    });

    testWidgets('$name: the largest Arabic with the largest text on a small '
        'phone', (tester) async {
      await show(
        tester,
        page(),
        size: 40,
        textScale: 1.5,
        screen: const Size(320, 640),
      );
      final list = find.byType(Scrollable).last;
      for (var i = 0; i < 6; i++) {
        await tester.drag(list, const Offset(0, -500));
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('duas: an opened dua is in the chosen size', (tester) async {
    await show(tester, const DuasScreen(), size: 36);
    await tester.tap(find.byIcon(Icons.expand_more_rounded).first);
    await tester.pumpAndSettle();
    expect(find.byType(ArabicTextBlock), findsOneWidget);
    expect(arabicSizes(tester), {36});
  });

  testWidgets('a pause mark stays with its word at the end of a line', (
    tester,
  ) async {
    const verse = 'وَالْأَرْضَ ۖ وَلَا يَئُودُهُ حِفْظُهُمَا ۚ وَهُوَ';
    await show(tester, const Material(child: ArabicTextBlock(verse)));
    final drawn = tester.widget<Text>(find.byType(Text)).data!;
    expect(drawn, isNot(contains(RegExp(' [\u06d6-\u06dc]'))));
    // Only that one space is of another kind; the words are as written.
    expect(drawn.replaceAll('\u00a0', ' '), verse);
    expect('\u00a0'.allMatches(drawn), hasLength(2));
  });

  testWidgets('settings: the slider shows the size and keeps it', (
    tester,
  ) async {
    await show(tester, const SettingsScreen());
    final row = find.text('Ukuran Tulisan Arab');
    await tester.ensureVisible(row);
    await tester.pump();
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(arabicSizes(tester), {24});

    final slider = tester.widget<Slider>(find.byType(Slider));
    expect(slider.divisions, 8);
    final place = tester.getRect(find.byType(Slider));
    await tester.runAsync(() async {
      slider.onChanged!(32);
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
    expect(find.text('32'), findsOneWidget);
    expect(arabicSizes(tester), {32});
    // The larger preview does not push the slider away from the finger.
    expect(tester.getRect(find.byType(Slider)), place);
    expect(settings().get(ArabicTextSizeNotifier.storageKey), 32);
  });
}
