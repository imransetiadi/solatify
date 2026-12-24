import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

/// AM and PM stay on the line of their time.
const String _noBreakSpace = '\u00A0';

final _24Hours = DateFormat('HH:mm');
final _12Hours = DateFormat('h:mm${_noBreakSpace}a', 'en_US');
final _12HoursWithoutPeriod = DateFormat('h:mm');

/// [time] the way the person's phone writes it: "18:28" or "6:28 PM".
String formatClockTime(DateTime time, {required bool uses24Hours}) =>
    (uses24Hours ? _24Hours : _12Hours).format(time);

/// "18:28" or "6:28", where there is no room for AM or PM and the name of the
/// prayer tells which of the two it is.
String formatShortClockTime(DateTime time, {required bool uses24Hours}) =>
    (uses24Hours ? _24Hours : _12HoursWithoutPeriod).format(time);

extension ClockTimeInContext on BuildContext {
  /// [time] as a page shows it.
  String clockTime(DateTime time) => formatClockTime(
    time,
    uses24Hours: MediaQuery.alwaysUse24HourFormatOf(this),
  );
}

/// Whether the phone is set to 24 hours. The app puts it into its
/// [MediaQuery], so that the pages, the notifications and the home screen
/// widget all write the times alike.
class PhoneClock extends StateNotifier<bool> with WidgetsBindingObserver {
  PhoneClock() : super(_setting) {
    WidgetsBinding.instance.addObserver(this);
  }

  static bool get _setting =>
      WidgetsBinding.instance.platformDispatcher.alwaysUse24HourFormat;

  // Flutter has no message of its own for this setting. It can only be changed
  // in another app, so it is read again on the way back.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) this.state = _setting;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

final uses24HoursProvider = StateNotifierProvider<PhoneClock, bool>(
  (ref) => PhoneClock(),
);
