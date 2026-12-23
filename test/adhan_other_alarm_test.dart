import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Two alarms at once, and neither can be made out: an alarm clock set for the
/// minute of the prayer, or the adhan of a second app.
void main() {
  final service = File(
    'android/app/src/main/kotlin/com/solatify/app/solatify/service/'
    'AdhanPlaybackService.kt',
  ).readAsStringSync();

  String body(String function) => RegExp(
    '$function\\([^)]*\\) \\{\n(.*?)\n    \\}\n',
    dotAll: true,
  ).firstMatch(service)!.group(1)!;

  test('the adhan listens when another app takes the sound', () {
    expect(
      service,
      contains('.setOnAudioFocusChangeListener(onFocusChange, handler)'),
    );
    // Android 7 asks in another way.
    expect(service, isNot(contains('requestAudioFocus(null')));
    expect(service, contains('abandonAudioFocus(onFocusChange)'));

    expect(
      service,
      contains('AUDIOFOCUS_LOSS_TRANSIENT -> pauseForOtherSound()'),
    );
    expect(service, contains('AUDIOFOCUS_GAIN -> goOnAfterOtherSound()'));
    expect(service, matches(RegExp(r'AUDIOFOCUS_LOSS -> \{[^}]*stopSelf\(\)')));
  });

  test('a paused adhan goes on, but not after more than a minute', () {
    expect(service, contains('LONGEST_WAIT = 60_000L'));
    expect(
      body('fun pauseForOtherSound'),
      allOf(
        contains('player.pause()'),
        contains('postDelayed(endAfterLongPause, LONGEST_WAIT)'),
      ),
    );
    expect(
      body('fun goOnAfterOtherSound'),
      allOf(
        contains('removeCallbacks(endAfterLongPause)'),
        contains('mediaPlayer?.start()'),
      ),
    );
  });

  test('an alarm that was faster is waited for, then the adhan begins in any '
      'case', () {
    final play = body('fun playAdhan');
    expect(
      play,
      contains(
        'if (isAlarmSounding() && SystemClock.elapsedRealtime() < latestStart)',
      ),
    );
    expect(play, contains('elapsedRealtime() + LONGEST_WAIT'));
    expect(play, matches(RegExp(r'\} else \{\s*startOrGiveUp\(\)')));
    expect(service, contains('usage == AudioAttributes.USAGE_ALARM'));
  });

  test('the phone does not fall asleep while the adhan waits', () {
    expect(body('fun playAdhan'), contains('stayAwake()'));
    expect(body('fun pauseForOtherSound'), contains('stayAwake()'));
    // Released in each case, and by itself if everything else fails.
    expect(
      body('fun releasePlayer'),
      allOf(
        contains('removeCallbacksAndMessages(null)'),
        contains('letSleep()'),
      ),
    );
    expect(service, contains('acquire(LONGEST_WAIT + 2 * CHECK_INTERVAL)'));
  });
}
