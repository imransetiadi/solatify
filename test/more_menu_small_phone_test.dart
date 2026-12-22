import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:solatify/core/navigation/app_routes.dart';
import 'package:solatify/core/navigation/router.dart';

void main() {
  // A 720x1280 Android phone with the three-button bar, and a phone on its
  // side: the sheet used to stop above Settings, its last entry.
  for (final (name, size) in [
    ('small phone', const Size(384, 683)),
    ('very short phone', const Size(360, 480)),
  ]) {
    testWidgets('Settings opens from the More menu on a $name', (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = size
        ..padding = const FakeViewPadding(top: 30, bottom: 48)
        ..viewPadding = const FakeViewPadding(top: 30, bottom: 48);
      addTearDown(tester.view.reset);

      GoRoute page(String path) =>
          GoRoute(path: path, builder: (_, _) => Text('page $path'));
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp.router(
            routerConfig: GoRouter(
              initialLocation: AppRoutes.home,
              routes: [
                ShellRoute(
                  builder: (_, _, child) => MainLayoutScreen(child: child),
                  routes: [page(AppRoutes.home), page(AppRoutes.settings)],
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lainnya'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final settings = find.text('Pengaturan');
      await tester.ensureVisible(settings);
      await tester.pumpAndSettle();
      expect(tester.getRect(settings).bottom, lessThan(size.height - 48));
      await tester.tap(settings);
      await tester.pumpAndSettle();
      expect(find.text('page ${AppRoutes.settings}'), findsOneWidget);
    });
  }
}
