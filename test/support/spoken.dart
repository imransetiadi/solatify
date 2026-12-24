import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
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
/// * a number without a name, such as "45" for a progress bar;
/// * a dialog or a bottom sheet that is not announced by a name of its own.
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

  final root = tester
      .binding
      .renderViews
      .first
      .owner!
      .semanticsOwner!
      .rootSemanticsNode!;
  visit(root);

  final sheet = find.byWidgetPredicate(
    (widget) => widget is Dialog || widget is BottomSheet,
  );
  if (sheet.evaluate().isNotEmpty) {
    final generic = MaterialLocalizations.of(sheet.evaluate().last);
    final name = _announced(root);
    if (['', generic.alertDialogLabel, generic.dialogLabel].contains(name)) {
      found.add('a window opens as "$name"');
    }
  }
  return found;
}

/// What Android and the iPhone say when a window opens: the first name in the
/// innermost one.
String _announced(SemanticsNode root) {
  SemanticsNode? window;
  void findWindow(SemanticsNode node) {
    if (node.flagsCollection.scopesRoute) window = node;
    node.visitChildren((child) {
      findWindow(child);
      return true;
    });
  }

  String nameIn(SemanticsNode node) {
    if (node.flagsCollection.namesRoute && node.label.isNotEmpty) {
      return node.label;
    }
    var name = '';
    node.visitChildren((child) {
      name = nameIn(child);
      return name.isEmpty;
    });
    return name;
  }

  findWindow(root);
  return window == null ? '' : nameIn(window!);
}
