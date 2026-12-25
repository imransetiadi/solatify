import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/utils/while_visible.dart';
import 'package:solatify/features/qibla/domain/entities/qibla_heading.dart';
import 'package:solatify/features/qibla/domain/repositories/qibla_heading_repository.dart';
import 'package:solatify/features/qibla/presentation/providers/qibla_heading_provider.dart';

class _Compass implements QiblaHeadingRepository {
  StreamController<QiblaHeading>? sensor;
  int starts = 0;

  bool get isOn => sensor?.hasListener ?? false;

  @override
  Stream<QiblaHeading> watchHeading({double? latitude, double? longitude}) {
    starts++;
    return (sensor = StreamController<QiblaHeading>()).stream;
  }
}

void main() {
  void go(WidgetTester tester, List<AppLifecycleState> states) =>
      states.forEach(tester.binding.handleAppLifecycleStateChanged);

  const leave = [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ];
  const comeBack = [
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ];

  testWidgets('the compass is off while the app cannot be seen', (
    tester,
  ) async {
    final compass = _Compass();
    final container = ProviderContainer(
      overrides: [qiblaHeadingRepositoryProvider.overrideWithValue(compass)],
    );
    addTearDown(container.dispose);
    final page = container.listen(qiblaHeadingProvider, (_, _) {});
    await tester.pump();
    expect(compass.isOn, isTrue);
    compass.sensor!.add(const QiblaHeading(degrees: 90));
    await tester.pump();

    go(tester, leave);
    await tester.pump();
    expect(compass.isOn, isFalse);
    // The needle stays where it was.
    expect(page.read().value?.degrees, 90);

    go(tester, comeBack);
    await tester.pump();
    expect(compass.isOn, isTrue);
    expect(compass.starts, 2);
    compass.sensor!.add(const QiblaHeading(degrees: 120));
    await tester.pump();
    expect(page.read().value?.degrees, 120);

    // Another app in the other half of the screen, or a call coming in.
    go(tester, [AppLifecycleState.inactive]);
    await tester.pump();
    expect(compass.isOn, isTrue);
    go(tester, [AppLifecycleState.resumed]);
    await tester.pump();
    expect(compass.starts, 2);

    page.close();
    await tester.pump(const Duration(milliseconds: 1));
    expect(compass.isOn, isFalse);
    go(tester, [...leave, ...comeBack]);
    await tester.pump();
    expect(compass.starts, 2);
  });

  testWidgets('what begins out of sight waits until the app is shown', (
    tester,
  ) async {
    go(tester, leave);
    var starts = 0;
    final heard = <int>[];
    final subscription = whileVisible(() {
      starts++;
      return Stream.value(7);
    }).listen(heard.add);
    await tester.pump();
    expect(starts, 0);

    go(tester, comeBack);
    await tester.pump();
    expect(starts, 1);
    expect(heard, [7]);
    unawaited(subscription.cancel());
  });
}
