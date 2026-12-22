import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:solatify/core/theme/theme.dart';

/// Keeps the phone's clock and battery icons readable on every page.
///
/// A page with an app bar sets them itself. A page without one, such as Home,
/// would otherwise keep whatever the page before it left behind.
class StatusBarIcons extends StatelessWidget {
  const StatusBarIcons({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.statusBarFor(Theme.of(context).brightness),
      child: child,
    );
  }
}
