import 'package:flutter/services.dart';

import '../domain/models/player_state.dart';
import '../domain/ports/player_engine_port.dart';

/// Reproductor de video: habla con `PlaybackEngine.kt` (Media3/ExoPlayer). El video se dibuja
/// en un `AndroidView` con [viewType].
class NativePlayerEngine implements IPlayerEngine {
  static const String viewType = 'io.github.jesusc1755.argos/player_view';

  static const MethodChannel _channel = MethodChannel('io.github.jesusc1755.argos/player');
  static const EventChannel _stateChannel = EventChannel('io.github.jesusc1755.argos/player_state');

  @override
  Stream<PlayerState> get states => _stateChannel.receiveBroadcastStream().map((event) => _toState(event as Map));

  @override
  Future<void> load(
    String url, {
    int? height,
    Duration start = Duration.zero,
    String? title,
    String? artist,
    String? thumbnailUrl,
  }) =>
      _channel.invokeMethod('load', {
        'url': url,
        'height': height ?? 0,
        'startMs': start.inMilliseconds,
        'title': title,
        'artist': artist,
        'thumbnailUrl': thumbnailUrl,
      });

  @override
  Future<void> play() => _channel.invokeMethod('play');

  @override
  Future<void> pause() => _channel.invokeMethod('pause');

  @override
  Future<void> seekTo(Duration position) => _channel.invokeMethod('seekTo', {'positionMs': position.inMilliseconds});

  @override
  Future<void> stop() => _channel.invokeMethod('stop');

  @override
  Future<void> setKeepScreenOn(bool keep) => _channel.invokeMethod('keepScreenOn', {'keep': keep});

  static PlayerState _toState(Map event) => PlayerState(
        isPlaying: event['playing'] == true,
        isBuffering: event['buffering'] == true,
        isEnded: event['ended'] == true,
        position: Duration(milliseconds: (event['position'] as num?)?.toInt() ?? 0),
        duration: Duration(milliseconds: (event['duration'] as num?)?.toInt() ?? 0),
        buffered: Duration(milliseconds: (event['buffered'] as num?)?.toInt() ?? 0),
        videoWidth: (event['width'] as num?)?.toInt() ?? 0,
        videoHeight: (event['height'] as num?)?.toInt() ?? 0,
        error: event['error'] as String?,
        verificationRequired: event['verificationRequired'] == true,
      );
}
