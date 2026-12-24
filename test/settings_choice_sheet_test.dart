import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/calculation_method_options.dart';
import 'package:solatify/features/settings/presentation/widgets/settings_choice_sheet.dart';

void main() {
  Future<void> open(WidgetTester tester, String selected) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showSettingsChoiceSheet<String>(
              context: context,
              title: 'Metode Perhitungan',
              selected: selected,
              choices: [
                for (final MapEntry(:key, :value)
                    in calculationMethodLabels.entries)
                  SettingsChoice(value: key, label: value),
              ],
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('every method in use is in sight when the list opens', (
    tester,
  ) async {
    for (final MapEntry(:key, :value) in calculationMethodLabels.entries) {
      await open(tester, key);
      expect(find.text(value).hitTestable(), findsOneWidget, reason: value);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('a choice near the top leaves the title in sight', (
    tester,
  ) async {
    await open(tester, calculationMethodLabels.keys.elementAt(2));
    expect(find.text('Metode Perhitungan').hitTestable(), findsOneWidget);
  });

  testWidgets('a value that is not in the list opens it at the top', (
    tester,
  ) async {
    await open(tester, 'gone');
    expect(find.text('Metode Perhitungan').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
