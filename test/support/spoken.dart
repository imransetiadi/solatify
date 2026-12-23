import 'dart:ui' show Tristate;

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

/// What makes a page hard to use by ear, found in what the app tells screen
/// readers (TalkBack, VoiceOver), switch access and voice control:
///
/// * a part that is read twice: a name around something of the same size that
///   has a name of its own, or a hint that repeats the text before it;
/// * a button that cannot be pressed: it says it is one, but offers no action;
/// * a button in one piece with the text above it, so that all of it is read
///   for the button, and again at every change when it is a live region;
/// * a number without a name, such as "45" for a progress bar.
List<String> spokenFaults(WidgetTester tester) {
  final found = <String>[];
  String nameOf(SemanticsData data) => [
    data.label,
    data.tooltip,
  ].where((text) => text.isNotEmpty).join(', ').replaceAll('\n', ' / ');

  void visit(SemanticsNode node) {
    final data = node.getSemanticsData();
    final flags = data.flagsCollection;
    final name = nameOf(data);
    if (!flags.isHidden) {
      if (flags.isButton &&
          flags.isEnabled != Tristate.isFalse &&
          !data.hasAction(SemanticsAction.tap)) {
        found.add('"$name" is a button without an action');
      }
      if (flags.isButton && flags.isHeader) {
        found.add('"$name" is a heading and a button in one');
      }
      if (data.value.isNotEmpty && name.isEmpty && !flags.isTextField) {
        found.add('"${data.value}" has no name');
      }
      if (data.hint.isNotEmpty && data.label.contains(data.hint)) {
        found.add('"$name" repeats its hint');
      }
    }
    // Then the parts are not read on their own.
    if (node.mergeAllDescendantsIntoThisNode) return;
    node.visitChildren((child) {
      final inner = child.getSemanticsData();
      if (name.isNotEmpty &&
          nameOf(inner).isNotEmpty &&
          child.rect.size == node.rect.size &&
          !flags.isAccessibilityFocusBlocked) {
        found.add('"$name" is read, and then "${nameOf(inner)}"');
      }
      visit(child);
      return true;
    });
  }

  visit(
    tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  return found;
}
