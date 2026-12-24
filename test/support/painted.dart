import 'package:flutter/rendering.dart';

/// The objects that are painted while [action] runs. What lies in a layer of
/// its own is not among them, unless it changed.
Future<List<Type>> paintedDuring(Future<void> Function() action) async {
  final painted = <Type>[];
  debugOnProfilePaint = (object) => painted.add(object.runtimeType);
  try {
    await action();
  } finally {
    debugOnProfilePaint = null;
  }
  return painted;
}
