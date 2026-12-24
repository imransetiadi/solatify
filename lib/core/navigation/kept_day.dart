import 'package:flutter/material.dart';

/// The day that the user chose on a page; null follows today. Comes back when
/// Android ended the app in the background, but only on the same day: opened
/// the next morning, the page begins with today.
class RestorableChosenDay extends RestorableValue<DateTime?> {
  RestorableChosenDay({required this.now, DateTime? initial})
    : _initial = initial;

  final DateTime Function() now;
  final DateTime? _initial;

  @override
  DateTime? createDefaultValue() => _initial;

  @override
  void didUpdateValue(DateTime? oldValue) => notifyListeners();

  @override
  Object? toPrimitives() => [_primitive(now()), _primitive(value)];

  @override
  DateTime? fromPrimitives(Object? data) {
    if (data case [
      final int chosenOn,
      final int chosen,
    ] when chosenOn == _primitive(now())) {
      return DateTime(chosen ~/ 10000, chosen ~/ 100 % 100, chosen % 100);
    }
    return createDefaultValue();
  }

  static int? _primitive(DateTime? day) =>
      day == null ? null : day.year * 10000 + day.month * 100 + day.day;
}
