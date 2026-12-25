import 'dart:async';

import 'package:flutter/widgets.dart';

/// What [start] gives, for as long as the app can be seen.
///
/// Behind another app or with the screen off nobody listens, so that a sensor
/// stops and does not empty the battery. Once the app is back, [start] is
/// called again. Beside another app (split screen) it goes on.
Stream<T> whileVisible<T>(Stream<T> Function() start) {
  final controller = StreamController<T>();
  AppLifecycleListener? lifecycle;
  StreamSubscription<T>? subscription;

  void listen() => subscription ??= start().listen(
    controller.add,
    onError: controller.addError,
  );

  void stop() {
    subscription?.cancel();
    subscription = null;
  }

  controller
    ..onListen = () {
      lifecycle = AppLifecycleListener(onShow: listen, onHide: stop);
      final state = WidgetsBinding.instance.lifecycleState;
      if (state != AppLifecycleState.hidden &&
          state != AppLifecycleState.paused) {
        listen();
      }
    }
    ..onCancel = () {
      lifecycle?.dispose();
      stop();
    };
  return controller.stream;
}
