# Copy of audio_service 0.18.19

From https://pub.dev/packages/audio_service (MIT, see `LICENSE`), without its
tests and example. `just_audio_background` uses it for the recitation in the
background.

One function is changed: `AudioService.stop` in
`android/src/main/java/com/ryanheise/audioservice/AudioService.java`. It now
leaves the foreground and releases the wake lock.

Why: from Android 12 on the app keeps its service while the recitation is
paused (`androidStopForegroundOnPause: false`), because Android would not let it
start one again after the adhan or a call. With that setting only the end of the
service let go of the notification and of the processor. But `stopSelf()` does
not end a service as long as an activity is bound to it, so after closing the
recitation the phone was kept awake until the app itself was gone. Seen on an
Android 14 emulator.

`test/recitation_pause_test.dart` checks that the change is there. When you
update to another version, keep it, or check with `adb shell dumpsys power` that
no wake lock of `AudioService` is left after closing a paused recitation.
