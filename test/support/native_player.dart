import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Stands in for the native side of just_audio and notes what it is told.
class NativePlayer {
  NativePlayer(this.messenger) {
    messenger.setMockMethodCallHandler(
      const MethodChannel('com.ryanheise.just_audio.methods'),
      (call) async {
        if (call.method == 'init') {
          final id = (call.arguments as Map)['id'];
          messenger
            ..setMockMethodCallHandler(
              MethodChannel('com.ryanheise.just_audio.methods.$id'),
              _handle,
            )
            ..setMockStreamHandler(
              EventChannel('com.ryanheise.just_audio.events.$id'),
              MockStreamHandler.inline(
                onListen: (_, events) => _events = events,
              ),
            )
            ..setMockStreamHandler(
              EventChannel('com.ryanheise.just_audio.data.$id'),
              MockStreamHandler.inline(onListen: (_, data) => _data = data),
            );
        }
        return <String, Object?>{};
      },
    );
  }

  final TestDefaultBinaryMessenger messenger;
  MockStreamHandlerEventSink? _events;
  MockStreamHandlerEventSink? _data;
  int? loopMode;
  bool isPlaying = false;
  final loaded = <List<String>>[];
  int? startIndex;

  /// What the player has now.
  final sounds = <String>[];

  /// How many verses the player still has.
  int get count => sounds.length;

  /// The play button of the notification reaches the player directly; the app
  /// only hears of it.
  void startFromNotification() {
    isPlaying = true;
    _data?.success({'playing': true});
  }

  /// Verse number [index] of the list is recited, from [position] on, or it is
  /// [finished].
  void reach(
    int index, {
    bool finished = false,
    Duration position = Duration.zero,
  }) {
    const ready = 3, completed = 4;
    _events?.success({
      'processingState': finished ? completed : ready,
      'updateTime': DateTime.now().millisecondsSinceEpoch,
      'updatePosition': finished ? 5000000 : position.inMicroseconds,
      'bufferedPosition': 0,
      'duration': 5000000,
      'currentIndex': index,
    });
  }

  /// What ExoPlayer and AVPlayer report when verse number [index] of the list
  /// cannot be loaded, or [code] for another reason.
  void breakOff(int index, {int code = 0}) => _events?.success({
    'processingState': 0,
    'updateTime': DateTime.now().millisecondsSinceEpoch,
    'updatePosition': 0,
    'bufferedPosition': 0,
    'duration': null,
    'currentIndex': index,
    'errorCode': code,
    'errorMessage': 'Source error',
  });

  static List<String> _uris(List<Object?> sources) => [
    for (final source in sources) (source as Map)['uri'] as String,
  ];

  Future<Object?> _handle(MethodCall call) async {
    final arguments = call.arguments as Map;
    if (call.method == 'setLoopMode') loopMode = arguments['loopMode'] as int;
    if (call.method == 'play') isPlaying = true;
    if (call.method == 'pause') isPlaying = false;
    if (call.method == 'concatenatingRemoveRange') {
      sounds.removeRange(
        arguments['startIndex'] as int,
        arguments['endIndex'] as int,
      );
    }
    if (call.method == 'concatenatingInsertAll') {
      sounds.insertAll(
        arguments['index'] as int,
        _uris(arguments['children'] as List),
      );
    }
    if (call.method == 'load') {
      final source = arguments['audioSource'] as Map;
      loaded.add(_uris(source['children'] as List));
      sounds
        ..clear()
        ..addAll(loaded.last);
      startIndex = arguments['initialIndex'] as int?;
      reach(startIndex ?? 0);
    }
    return <String, Object?>{'duration': 5000000};
  }
}
