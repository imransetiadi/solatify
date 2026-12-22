import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/main.dart';

void main() {
  // Voice Access and other assistive tools on Android send "unknown".
  for (final kind in PointerDeviceKind.values) {
    // A trackpad scrolls through its own pan events.
    if (kind == PointerDeviceKind.trackpad) continue;
    testWidgets('pages can be dragged with: ${kind.name}', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          scrollBehavior: const SolatifyScrollBehavior(),
          home: ListView(
            children: [
              for (var i = 0; i < 40; i++)
                SizedBox(height: 60, child: Text('Row $i')),
            ],
          ),
        ),
      );
      final before = tester.getTopLeft(find.text('Row 5')).dy;
      await tester.drag(find.text('Row 5'), const Offset(0, -200), kind: kind);
      await tester.pump();
      expect(tester.getTopLeft(find.text('Row 5')).dy, lessThan(before));
    });
  }
}
