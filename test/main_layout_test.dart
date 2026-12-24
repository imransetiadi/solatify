import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:solatify/core/navigation/app_routes.dart';
import 'package:solatify/core/navigation/router.dart';
import 'package:solatify/core/theme/theme.dart';

void main() {
  Future<void> pumpShell(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: AppRoutes.home,
      routes: [
        ShellRoute(
          builder: (context, state, child) => MainLayoutScreen(child: child),
          routes: [
            GoRoute(
              path: AppRoutes.home,
              builder: (context, state) =>
                  const Scaffold(body: Center(child: Text('page'))),
            ),
            GoRoute(
              path: AppRoutes.schedule,
              builder: (context, state) =>
                  const Scaffold(body: Center(child: Text('schedule page'))),
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp.router(
          theme: AppTheme.lightTheme,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('phone in landscape: the rail scrolls instead of overflowing', (
    tester,
  ) async {
    // iPhone 16 Pro / Pixel-class phone turned sideways.
    await pumpShell(tester, const Size(874, 402));

    expect(tester.takeException(), isNull);
    expect(find.byType(NavigationRail), findsOneWidget);

    // The last destination (Settings) can be scrolled to and tapped.
    final settingsIcon = find.byIcon(Icons.settings_outlined);
    await tester.ensureVisible(settingsIcon);
    await tester.pumpAndSettle();
    expect(tester.getRect(settingsIcon).bottom, lessThanOrEqualTo(402));
  });

  for (final (name, size) in [
    ('phone in landscape', const Size(740, 360)),
    ('tablet upright', const Size(820, 1180)),
    ('tablet in landscape', const Size(1280, 800)),
    ('phone upright', const Size(390, 844)),
  ]) {
    // The page covers what was painted before it for a screen reader, which
    // took the whole rail away from people who use TalkBack or VoiceOver.
    testWidgets('$name: a screen reader finds the destinations and the page', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpShell(tester, size);

      final home = find.semantics.byLabel(RegExp('^Beranda'));
      expect(home, findsOne);
      expect(
        find.semantics.byLabel(RegExp(r'^(Jadwal|Qur.an|Konten)')),
        findsExactly(3),
      );
      expect(find.semantics.byLabel('page'), findsOne);

      tester.semantics.tap(find.semantics.byLabel(RegExp('^Jadwal')));
      await tester.pumpAndSettle();
      expect(find.semantics.byLabel('schedule page'), findsOne);
      semantics.dispose();
    });
  }

  testWidgets('tablet keeps the labelled rail without overflow', (
    tester,
  ) async {
    await pumpShell(tester, const Size(820, 1180));

    expect(tester.takeException(), isNull);
    expect(find.text('Pengaturan'), findsOneWidget);
  });
}
