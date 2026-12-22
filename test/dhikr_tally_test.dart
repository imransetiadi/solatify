import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/navigation/app_routes.dart';
import 'package:solatify/core/navigation/router.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/core/utils/search_text.dart';
import 'package:solatify/features/dhikr/presentation/providers/dhikr_tally_provider.dart';
import 'package:solatify/features/dhikr/presentation/screens/dhikr_screen.dart';
import 'package:solatify/features/islamic_content/presentation/providers/islamic_content_search_provider.dart';

void main() {
  late Directory tempDir;
  late List<String> haptics;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('dhikr_tally_test');
    Hive.init(tempDir.path);
    await initializeDateFormatting('id_ID', null);
    for (final name in [
      HiveService.settingsBoxName,
      HiveService.trackerBoxName,
      HiveService.locationBoxName,
      HiveService.quranIndexBoxName,
      HiveService.quranBookmarksBoxName,
    ]) {
      await Hive.openBox<dynamic>(name);
    }
    haptics = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            haptics.add('${call.arguments}'.split('.').last);
          }
          return null;
        });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
    await Hive.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  Future<void> save(WidgetTester tester, Object value) => tester.runAsync(
    () => Hive.box<dynamic>(
      HiveService.settingsBoxName,
    ).put(DhikrTallyNotifier.storageKey, value),
  );

  Future<void> open(WidgetTester tester, {Size size = const Size(360, 700)}) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    return tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const DhikrScreen(startTab: DhikrTab.tally),
        ),
      ),
    );
  }

  final button = find.text('dari 33');

  testWidgets('a tap counts, and the phone vibrates harder at the goal', (
    tester,
  ) async {
    await save(tester, {'count': 31, 'goal': 33});
    await open(tester);
    expect(find.text('31'), findsOneWidget);

    await tester.tap(button);
    await tester.pump();
    expect(find.text('32'), findsOneWidget);
    await tester.tap(button);
    await tester.pump();
    expect(find.text('Sasaran 33 tercapai'), findsOneWidget);
    // Counting goes on after the goal.
    await tester.tap(find.text('Sasaran 33 tercapai'));
    await tester.pump();
    expect(find.text('34'), findsOneWidget);
    expect(haptics, ['selectionClick', 'mediumImpact', 'selectionClick']);
  });

  testWidgets('nearly the whole page is the button', (tester) async {
    await open(tester);
    final area = tester.getSize(
      find.ancestor(of: button, matching: find.byType(InkWell)).first,
    );
    expect(area.width, greaterThan(300));
    expect(area.height, greaterThan(250));
  });

  testWidgets('the number stays until the user starts again', (tester) async {
    await open(tester);
    await tester.tap(button);
    await tester.pump();
    await tester.tap(button);
    await tester.pump();
    await open(tester);
    expect(find.text('2'), findsOneWidget);

    await tester.tap(find.text('Kurangi 1'));
    await tester.pump();
    expect(find.text('1'), findsOneWidget);

    await tester.tap(find.text('Ulang dari 0'));
    await tester.pumpAndSettle();
    expect(find.text('0'), findsOneWidget);
    await tester.tap(find.text('Urungkan'));
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('any goal can be set, or none', (tester) async {
    await open(tester);
    await tester.tap(find.text('100'));
    await tester.pump();
    expect(find.text('dari 100'), findsOneWidget);

    await tester.tap(find.text('Lainnya...'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '500');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('dari 500'), findsOneWidget);
    expect(find.text('Lainnya: 500'), findsOneWidget);

    // Nothing entered: the goal stays.
    await tester.tap(find.text('Lainnya: 500'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('dari 500'), findsOneWidget);

    await tester.tap(find.text('Tanpa sasaran'));
    await tester.pumpAndSettle();
    expect(find.text('Ketuk untuk menghitung'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('fits a phone on its side: the page scrolls', (tester) async {
    await open(tester, size: const Size(640, 320));
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Ulang dari 0'));
    await tester.pumpAndSettle();
    expect(find.text('Ulang dari 0').hitTestable(), findsOneWidget);
  });

  testWidgets('a screen reader hears the number and can count', (tester) async {
    final semantics = tester.ensureSemantics();
    await save(tester, {'count': 5, 'goal': 33});
    await open(tester);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Hitung')),
      isSemantics(
        label: 'Hitung',
        value: '5 dari 33',
        isButton: true,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('the search of Konten finds it and opens the counter', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final index = (await tester.runAsync(
      () => container.read(islamicContentSearchIndexProvider.future),
    ))!;
    for (final (query, english) in [
      ('tasbih digital', false),
      ('penghitung', false),
      ('tasbeeh', true),
      ('counter', true),
    ]) {
      final found = index.where(
        (item) => item.matches(SearchText(query), english: english),
      );
      expect(
        found.map((item) => item.route),
        contains(AppRoutes.dhikrTally),
        reason: query,
      );
    }

    goRouter.go(AppRoutes.dhikrTally);
    await tester.pumpWidget(
      ProviderScope(child: MaterialApp.router(routerConfig: goRouter)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sasaran'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  test('an unreadable tally starts from zero', () {
    for (final stored in [
      null,
      'x',
      {'count': -3, 'goal': 'many'},
      {'count': 2.5},
    ]) {
      final tally = DhikrTally.fromStored(stored);
      expect((tally.count, tally.goal), (0, 33), reason: '$stored');
    }
  });
}
