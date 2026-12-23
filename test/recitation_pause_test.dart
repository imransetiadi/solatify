import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/features/quran/data/background_recitation.dart';
import 'package:solatify/features/quran/data/bundled_quran.dart';
import 'package:solatify/features/quran/data/recitation_store.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';

import 'support/native_player.dart';

/// Android 12 and later: a recitation that is paused for the adhan or a call
/// keeps its service, otherwise Android ends it soon after it goes on. The
/// phone stays awake for that, so a long pause behind other apps is ended.
void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const longest = Duration(milliseconds: 60);
  Future<void> wait(Duration time) => Future<void>.delayed(time);

  late final Surah baqarah;
  setUpAll(() async => baqarah = await BundledQuran().surah(2));

  late NativePlayer native;
  late Directory folder;
  late QuranAudioNotifier audio;

  setUp(() async {
    BackgroundRecitation.staysWhilePaused = true;
    native = NativePlayer(binding.defaultBinaryMessenger);
    folder = await Directory.systemTemp.createTemp('pause');
    audio = QuranAudioNotifier(
      RecitationStore(
        parentFolder: () async => folder,
        temporaryFolder: () async => folder,
      ),
      () => false,
      longestPause: longest,
    );
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await audio.playSurahSequentially(baqarah, from: 3);
    await wait(Duration.zero);
  });
  tearDown(() async {
    audio.dispose();
    BackgroundRecitation.staysWhilePaused = false;
    await folder.delete(recursive: true);
  });

  void leaveTheApp() => [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ].forEach(binding.handleAppLifecycleStateChanged);
  void comeBack() => [
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ].forEach(binding.handleAppLifecycleStateChanged);

  test('a long pause behind other apps ends the recitation', () async {
    leaveTheApp();
    await wait(longest * 2);
    expect(audio.state.isPlaying, isTrue, reason: 'it is not paused');

    await audio.pause();
    await wait(longest * 2);
    expect(audio.state.isActive, isFalse);
    expect(native.isPlaying, isFalse);
  });

  test('a short pause does not', () async {
    leaveTheApp();
    await audio.pause();
    await wait(longest ~/ 3);
    await audio.resume();
    await wait(longest * 2);
    expect(audio.state.isPlaying, isTrue);
    expect(audio.state.playingVerse, 3);
  });

  test('nor does a long one while the app is open', () async {
    await audio.pause();
    await wait(longest * 2);
    expect(audio.state.isActive, isTrue);

    leaveTheApp();
    await wait(longest ~/ 3);
    comeBack();
    await wait(longest * 2);
    expect(audio.state.isActive, isTrue, reason: 'back in time');
  });

  test('older phones let go of the service when paused', () async {
    BackgroundRecitation.staysWhilePaused = false;
    leaveTheApp();
    await audio.pause();
    await wait(longest * 2);
    expect(audio.state.isActive, isTrue);
  });

  test('the service stays while paused from Android 12 on', () async {
    const device = MethodChannel('solatify/android_device');
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      binding.defaultBinaryMessenger.setMockMethodCallHandler(device, null);
    });
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    for (final (sdk, stays) in [(30, false), (31, true), (34, true)]) {
      binding.defaultBinaryMessenger.setMockMethodCallHandler(
        device,
        (call) async => call.method == 'sdk' ? sdk : null,
      );
      await BackgroundRecitation.readPhone();
      expect(BackgroundRecitation.staysWhilePaused, stays, reason: '$sdk');
    }
  });

  test('closing the recitation lets the phone sleep', () {
    final service = File(
      'packages/audio_service/android/src/main/java/com/ryanheise/'
      'audioservice/AudioService.java',
    ).readAsStringSync();
    final stop = service.substring(
      service.indexOf('public void stop() {'),
      service.indexOf('public void onDestroy() {'),
    );
    expect(
      stop.indexOf('exitForegroundState();'),
      inInclusiveRange(0, stop.indexOf('deactivateMediaSession();')),
      reason:
          'a paused service has the wake lock, and Android does not take '
          'away the notification of one in the foreground',
    );
  });
}
