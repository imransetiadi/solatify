import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Left on a page of the phone, such as the file picker, and opened again with
/// its icon, Android opened a second window of the app when the first one had
/// been opened with another intent than the icon's. The way back then led to
/// the first one, which stayed white.
void main() {
  const main = 'android/app/src/main/kotlin/com/solatify/app/solatify';

  test('everything opens the app with the intent of its icon', () {
    final opens = [
      for (final file in Directory(main).listSync(recursive: true))
        if (file is File)
          if (file.readAsStringSync().contains('MainActivity::class.java'))
            file.path.split('/').last,
    ];
    expect(opens, ['PrayerAlarmScheduler.kt']);

    final scheduler = File(
      '$main/notifications/PrayerAlarmScheduler.kt',
    ).readAsStringSync();
    final intent = scheduler
        .split('fun openAppIntent')
        .last
        .split('\n\n')
        .first;
    expect(intent, contains('.setAction(Intent.ACTION_MAIN)'));
    expect(intent, contains('.addCategory(Intent.CATEGORY_LAUNCHER)'));
    expect(
      File('$main/widget/PrayerWidgetProvider.kt').readAsStringSync(),
      contains('PrayerAlarmScheduler.openAppIntent(context)'),
    );
  });

  test('a window that was replaced starts again', () {
    final activity = File('$main/MainActivity.kt').readAsStringSync();
    expect(activity, contains('override fun detachFromFlutterEngine()'));
    expect(activity, contains('if (isReplaced) recreate()'));
  });
}
