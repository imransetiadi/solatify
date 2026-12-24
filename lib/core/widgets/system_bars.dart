import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:solatify/core/theme/theme.dart';

/// Keeps the phone's clock, battery icons and navigation buttons readable on
/// every page.
///
/// A page with an app bar sets them itself. A page without one, such as Home,
/// would otherwise keep whatever the page before it left behind.
class SystemBars extends StatefulWidget {
  const SystemBars({super.key, required this.child});

  final Widget child;

  @override
  State<SystemBars> createState() => _SystemBarsState();
}

class _SystemBarsState extends State<SystemBars> with WidgetsBindingObserver {
  bool _wasClosed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Closed with Back, the app goes on without a window, and Flutter forgets
  /// which colours it sent, for the next window needs them too. But a frame
  /// that was still under way sends them once more, to no one, and then the
  /// next window never gets them: a grey bar with white icons on a light page.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final isClosed = state == AppLifecycleState.detached;
    if (_wasClosed && !isClosed) {
      SystemChrome.handleAppLifecycleStateChanged(AppLifecycleState.detached);
    }
    _wasClosed = isClosed;
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.systemBarsFor(Theme.of(context).brightness),
      child: widget.child,
    );
  }
}
