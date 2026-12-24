import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/localization/app_localizations.dart';

/// The notice that Android shows after a flight, while the app is closed.
void main() {
  const main = 'android/app/src/main';
  final code = File(
    '$main/kotlin/com/solatify/app/solatify/notifications/OtherZoneNotice.kt',
  ).readAsStringSync();

  test('says the same as the card on Home', () {
    for (final language in ['id', 'en']) {
      final l = AppLocalizations(Locale(language));
      expect(code, contains('"${l.otherZoneTitle}"'));
      expect(code, contains('"${l.otherZoneNote(r'$city')} '));
    }
  });

  test('Android wakes it when the phone takes another time zone', () {
    final manifest = File('$main/AndroidManifest.xml').readAsStringSync();
    final receiver = RegExp(
      r'<receiver\s+android:name="\.notifications\.PhoneZoneReceiver"'
      r'\s+android:exported="false">(.*?)</receiver>',
      dotAll: true,
    ).firstMatch(manifest);
    expect(
      receiver?.group(1),
      contains('android.intent.action.TIMEZONE_CHANGED'),
    );
  });

  test('the keys are those that the app sends', () {
    final activity = File(
      '$main/kotlin/com/solatify/app/solatify/MainActivity.kt',
    ).readAsStringSync();
    expect(activity, contains('call.argument<String>("city")'));
    expect(activity, contains('call.argument<String>("timezone")'));
  });
}
