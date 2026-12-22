import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/navigation/app_routes.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/features/islamic_content/presentation/providers/islamic_content_search_provider.dart';
import 'package:solatify/features/islamic_content/presentation/screens/islamic_content_screen.dart';
import 'package:solatify/features/islamic_content/presentation/widgets/content_detail_sheet.dart';

Widget _app(Widget home, {String language = 'id'}) => ProviderScope(
  child: MaterialApp(
    theme: AppTheme.lightTheme,
    locale: Locale(language),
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

/// A page with one button that opens the sheet for [item].
Widget _opener(IslamicContentSearchItem item, {VoidCallback? onOpenList}) =>
    Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () => showContentDetailSheet(
            context,
            item: item,
            onOpenList: onOpenList ?? () {},
          ),
          child: const Text('open'),
        ),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<IslamicContentSearchItem> items;

  setUpAll(() async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    items = await container.read(islamicContentSearchIndexProvider.future);
  });

  testWidgets('tapping a search hit shows that item, not its list', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const IslamicContentScreen()));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'sebelum tidur');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Doa Sebelum Tidur'));
    await tester.pumpAndSettle();

    final dua = items.firstWhere((item) => item.title == 'Doa Sebelum Tidur');
    expect(find.text(dua.arabicText), findsOneWidget);
    expect(find.text(dua.latinText), findsOneWidget);
    expect(find.text('Sumber: ${dua.source}'), findsOneWidget);

    // Closing it brings back the results.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text(dua.arabicText), findsNothing);
    expect(find.text('Doa Sebelum Tidur'), findsOneWidget);
  });

  testWidgets('the full list is one tap away', (tester) async {
    final item = items.firstWhere((item) => item.route == AppRoutes.duas);
    var opened = 0;
    await tester.pumpWidget(_app(_opener(item, onOpenList: () => opened++)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lihat semua: Doa Harian'));
    await tester.pumpAndSettle();
    expect(opened, 1);
    expect(find.text('Lihat semua: Doa Harian'), findsNothing);
  });

  testWidgets('a prayer step says what to do before what to recite', (
    tester,
  ) async {
    final step = items.firstWhere((item) => item.meaning.isNotEmpty);
    await tester.pumpWidget(_app(_opener(step), language: 'en'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top(step.subtitleEn), lessThan(top(step.arabicText)));
    expect(top(step.arabicText), lessThan(top(step.meaningEn)));
  });

  testWidgets('every kind of item fits a 320 px phone with large letters', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    int length(IslamicContentSearchItem item) =>
        item.arabicText.length + item.latinText.length + item.subtitle.length;
    final longest = <String, IslamicContentSearchItem>{};
    for (final item in items.where((item) => !item.isPage)) {
      final current = longest[item.category];
      if (current == null || length(item) > length(current)) {
        longest[item.category] = item;
      }
    }
    expect(longest, hasLength(7));

    for (final item in longest.values) {
      for (final language in ['id', 'en']) {
        await tester.pumpWidget(_app(_opener(item), language: language));
        await tester.pumpAndSettle();
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: item.title);
        // The way to the full list stays in view however long the text is.
        expect(
          tester.getBottomLeft(find.byType(OutlinedButton)).dy,
          lessThanOrEqualTo(640),
          reason: item.title,
        );
        await tester.tapAt(const Offset(10, 2));
        await tester.pumpAndSettle();
      }
    }
  });
}
