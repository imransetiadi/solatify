import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:solatify/core/theme/theme.dart';

/// Keeps the phone's clock, battery icons and navigation buttons readable on
/// every page.
///
/// A page with an app bar sets them itself. A page without one, such as Home,
/// would otherwise keep whatever the page before it left behind.
class SystemBars extends StatelessWidget {
  const SystemBars({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.systemBarsFor(Theme.of(context).brightness),
      child: child,
    );
  }
}
