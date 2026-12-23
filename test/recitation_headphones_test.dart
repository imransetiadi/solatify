// ignore_for_file: experimental_member_use

import 'dart:async';
import 'dart:io';

import 'package:audio_session/audio_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/features/quran/data/bundled_quran.dart';
import 'package:solatify/features/quran/data/recitation_store.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';

import 'support/native_player.dart';

/// A recitation in the headphones pauses for the adhan. Whoever takes them off
/// to go and pray must not hear it go on aloud in the mosque.
void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  late final Surah baqarah;
  setUpAll(() async => baqarah = await BundledQuran().surah(2));

  late NativePlayer native;
  late Directory folder;
  late QuranAudioNotifier audio;
  late StreamController<AudioInterruptionEvent> interruptions;
  late StreamController<void> noisy;
  late StreamController<AudioDevicesChangedEvent> devices;
  late List<bool> asked;

  setUp(() async {
    native = NativePlayer(binding.defaultBinaryMessenger);
    folder = await Directory.systemTemp.createTemp('headphones');
    interruptions = StreamController();
    noisy = StreamController();
    devices = StreamController();
    asked = [];
    audio = QuranAudioNotifier(
      RecitationStore(
        parentFolder: () async => folder,
        temporaryFolder: () async => folder,
      ),
      () => false,
    );
    audio.interruptions.listen(
      interruptions: interruptions.stream,
      becomingNoisy: noisy.stream,
      devices: devices.stream,
      setActive: (active) async {
        asked.add(active);
        return true;
      },
    );
    await audio.playSurahSequentially(baqarah, from: 3);
    await pumpEventQueue();
    expect(native.isPlaying, isTrue);
  });
  tearDown(() async {
    audio.dispose();
    await folder.delete(recursive: true);
  });

  Future<void> adhanBegins() {
    interruptions.add(
      AudioInterruptionEvent(true, AudioInterruptionType.pause),
    );
    return pumpEventQueue();
  }

  Future<void> adhanEnds([
    AudioInterruptionType type = AudioInterruptionType.pause,
  ]) {
    interruptions.add(AudioInterruptionEvent(false, type));
    return pumpEventQueue();
  }

  Future<void> remove(AudioDeviceType type, {bool isOutput = true}) {
    devices.add(
      AudioDevicesChangedEvent(
        devicesAdded: {},
        devicesRemoved: {
          AudioDevice(
            id: '1',
            name: 'device',
            isInput: !isOutput,
            isOutput: isOutput,
            type: type,
          ),
        },
      ),
    );
    return pumpEventQueue();
  }

  test('the recitation pauses for the adhan and goes on afterwards', () async {
    await adhanBegins();
    expect(native.isPlaying, isFalse);
    expect(audio.state.isPlaying, isFalse);

    await adhanEnds();
    expect(native.isPlaying, isTrue);
    expect(audio.state.playingVerse, 3);
  });

  test(
    'it stays paused when the headphones were pulled out meanwhile',
    () async {
      await adhanBegins();
      noisy.add(null);
      await pumpEventQueue();
      await adhanEnds();
      expect(native.isPlaying, isFalse);
      expect(audio.state.isActive, isTrue, reason: 'one tap goes on');

      await audio.resume();
      await pumpEventQueue();
      expect(native.isPlaying, isTrue);
    },
  );

  test('also during a call, when Android only lists the devices', () async {
    await adhanBegins();
    await remove(AudioDeviceType.bluetoothA2dp);
    await adhanEnds();
    expect(native.isPlaying, isFalse);
  });

  test('other devices that go away do not matter', () async {
    await adhanBegins();
    await remove(AudioDeviceType.hdmi);
    await remove(AudioDeviceType.wiredHeadset, isOutput: false);
    await adhanEnds();
    expect(native.isPlaying, isTrue);
  });

  test('pulled out while it plays, the recitation pauses', () async {
    noisy.add(null);
    await pumpEventQueue();
    expect(native.isPlaying, isFalse);
    // An adhan after that changes nothing.
    await adhanBegins();
    await adhanEnds();
    expect(native.isPlaying, isFalse);
  });

  test('a short sound does not pause it', () async {
    interruptions.add(AudioInterruptionEvent(true, AudioInterruptionType.duck));
    await pumpEventQueue();
    expect(native.isPlaying, isTrue);
  });

  test('it does not go on when iOS says it should not', () async {
    await adhanBegins();
    await adhanEnds(AudioInterruptionType.unknown);
    expect(native.isPlaying, isFalse);
  });

  test(
    'started during the adhan, the recitation takes the sound back',
    () async {
      // Given up first, or Android is not asked again and both would sound.
      Future<void> expectTakenBack() async {
        await pumpEventQueue();
        expect(native.isPlaying, isTrue);
        expect(asked, [false, true]);
        asked.clear();
      }

      await adhanBegins();
      await audio.resume();
      await expectTakenBack();

      await adhanBegins();
      await audio.playSurahSequentially(baqarah, from: 7);
      await expectTakenBack();

      await adhanBegins();
      expect(await audio.seekToVerse(2, 9), isTrue);
      await expectTakenBack();

      await adhanBegins();
      native.startFromNotification();
      await expectTakenBack();

      // Nobody else has the sound now, and after the adhan it comes back alone.
      await audio.pause();
      await audio.resume();
      await adhanBegins();
      await adhanEnds();
      expect(native.isPlaying, isTrue);
      expect(asked, isEmpty);
    },
  );

  test('what the user does meanwhile counts', () async {
    await adhanBegins();
    await audio.pause();
    await adhanEnds();
    expect(native.isPlaying, isFalse);

    await audio.resume();
    await adhanBegins();
    await audio.stop();
    await adhanEnds();
    expect(native.isPlaying, isFalse);
    expect(audio.state.isActive, isFalse);
  });
}
