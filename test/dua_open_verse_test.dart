import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/navigation/app_routes.dart';
import 'package:solatify/core/widgets/glass_container.dart';
import 'package:solatify/features/duas/presentation/screens/duas_screen.dart';

void main() {
  testWidgets('a dua from the Qur\'an opens its verse and comes back', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final router = GoRouter(
      initialLocation: AppRoutes.duas,
      routes: [
        GoRoute(
          path: AppRoutes.duas,
          builder: (context, state) => const DuasScreen(),
        ),
        GoRoute(
          path: '/quran/surah/:id',
          builder: (context, state) =>
              Scaffold(appBar: AppBar(), body: Text('${state.uri}')),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp.router(
          routerConfig: router,
          locale: const Locale('id'),
          supportedLocales: const [Locale('id'), Locale('en')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> openDua(String title) async {
      await tester.enterText(find.byType(TextField), title);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(GlassContainer, title));
      await tester.pumpAndSettle();
    }

    // From the hadith only: nothing to open.
    await openDua('Doa Sebelum Tidur');
    expect(find.text('Sumber: HR. Al-Bukhari 6324'), findsOneWidget);
    expect(find.text('Buka di Al-Qur\'an'), findsNothing);

    await openDua('Doa bagi Pasangan dan Keturunan');
    expect(find.text('Sumber: QS. Al-Furqan 74'), findsOneWidget);
    await tester.tap(find.text('Buka di Al-Qur\'an'));
    await tester.pumpAndSettle();
    expect(find.text('/quran/surah/25?scroll_to=74'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Sumber: QS. Al-Furqan 74'), findsOneWidget);
  });
}
