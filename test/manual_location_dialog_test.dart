import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/features/prayer_schedule/data/bundled_towns.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/town_search_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/manual_location_dialog.dart';

void main() {
  testWidgets('a city can be chosen after the page below has changed', (
    tester,
  ) async {
    // For example when a notification is tapped while the list is open.
    final showHost = ValueNotifier(true);
    addTearDown(showHost.dispose);
    final container = ProviderContainer(
      overrides: [
        townSearchProvider.overrideWith((ref) => BundledTowns.fallback),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: ValueListenableBuilder(
              valueListenable: showHost,
              builder: (_, show, _) => show
                  ? Consumer(
                      builder: (context, _, _) => TextButton(
                        onPressed: () => showManualLocationDialog(context),
                        child: const Text('open'),
                      ),
                    )
                  : const Text('another page'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    showHost.value = false;
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Medan');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Medan').last);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(container.read(locationProvider).label, contains('Medan'));
    expect(find.byType(AlertDialog), findsNothing);
  });
}
