import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// The title of a page without an [AppBar]. Android says it when the page
/// opens, as it does by itself for the title of an app bar.
///
/// The title of an app bar needs nothing: with a heading of its own inside,
/// the page would open without a name.
class PageTitle extends StatelessWidget {
  const PageTitle({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    // The iPhone goes to the first text of a page and reads that.
    namesRoute: switch (defaultTargetPlatform) {
      TargetPlatform.iOS || TargetPlatform.macOS => null,
      _ => true,
    },
    child: child,
  );
}
