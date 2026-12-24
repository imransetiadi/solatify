import 'package:flutter/material.dart';

/// Lets a screen reader announce a bottom sheet by its own [name] when it
/// opens. Without this Android says "Dialog" for every sheet, and the iPhone
/// says nothing.
///
/// Dialogs have `semanticLabel` for the same purpose. Their default is worse:
/// in Indonesian it is "Notifikasi".
class SheetName extends StatelessWidget {
  const SheetName({super.key, required this.name, required this.child});

  final String name;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    // Both systems announce the innermost window that has a name.
    scopesRoute: true,
    namesRoute: true,
    explicitChildNodes: true,
    label: name,
    child: child,
  );
}
