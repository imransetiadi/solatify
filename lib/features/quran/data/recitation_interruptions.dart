// The package calls its kinds of devices experimental; there is no other way
// to tell headphones from a screen.
// ignore_for_file: experimental_member_use

import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';

/// Pauses the recitation for the adhan, an alarm clock or a call and lets it
/// go on afterwards.
///
/// just_audio can do that too, but then the recitation goes on aloud when the
/// headphones were taken off meanwhile, for example to go and pray: a player
/// that is paused already does not take notice of that.
class RecitationInterruptions {
  RecitationInterruptions({
    required this.isPlaying,
    required this.pause,
    required this.goOn,
  });

  final bool Function() isPlaying;
  final void Function() pause;
  final void Function() goOn;

  final _subscriptions = <StreamSubscription<void>>[];
  Future<bool> Function(bool)? _setActive;

  /// Another app has the sound for a while.
  bool _isInterrupted = false;
  bool _goesOnAfterwards = false;

  /// Follows [session] from now on.
  void listenTo(AudioSession session) => listen(
    interruptions: session.interruptionEventStream,
    becomingNoisy: session.becomingNoisyEventStream,
    devices: session.devicesChangedEventStream,
    setActive: session.setActive,
  );

  void listen({
    required Stream<AudioInterruptionEvent> interruptions,
    required Stream<void> becomingNoisy,
    required Stream<AudioDevicesChangedEvent> devices,
    required Future<bool> Function(bool) setActive,
  }) {
    if (_subscriptions.isNotEmpty) return;
    _setActive = setActive;
    _subscriptions.addAll([
      interruptions.listen(_onInterruption),
      becomingNoisy.listen((_) => _headphonesGone()),
      // During a call Android does not always say that it becomes noisy.
      devices.listen((change) {
        if (change.devicesRemoved.any(_isWornOnTheHead)) _headphonesGone();
      }),
    ]);
  }

  /// The user decided something; the recitation does not go on by itself.
  void forget() => _goesOnAfterwards = false;

  /// To be called when the recitation begins to sound. If the user started it
  /// while another app has the sound, from the page or from the notification,
  /// Android was not asked for it again: the package believes that it still has
  /// it, and the adhan would go on underneath. Whoever gave it up can ask anew.
  Future<void> onStarted() async {
    forget();
    if (!_isInterrupted || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    _isInterrupted = false;
    try {
      await _setActive?.call(false);
      await _setActive?.call(true);
    } catch (error) {
      debugPrint('Taking the sound back failed: $error');
    }
  }

  void dispose() {
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _subscriptions.clear();
  }

  void _onInterruption(AudioInterruptionEvent event) {
    // A short sound over the recitation, such as that of a notification.
    if (event.type == AudioInterruptionType.duck) return;
    _isInterrupted = event.begin;
    if (event.begin) {
      if (!isPlaying()) return;
      pause();
      _goesOnAfterwards = true;
      return;
    }
    final goesOn =
        _goesOnAfterwards && event.type == AudioInterruptionType.pause;
    _goesOnAfterwards = false;
    if (goesOn) goOn();
  }

  void _headphonesGone() {
    _goesOnAfterwards = false;
    if (isPlaying()) pause();
  }

  static bool _isWornOnTheHead(AudioDevice device) =>
      device.isOutput &&
      const {
        AudioDeviceType.wiredHeadset,
        AudioDeviceType.wiredHeadphones,
        AudioDeviceType.usbAudio,
        AudioDeviceType.bluetoothA2dp,
        AudioDeviceType.bluetoothLe,
        AudioDeviceType.hearingAid,
      }.contains(device.type);
}
