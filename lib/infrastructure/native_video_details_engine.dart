import 'dart:convert';

import 'package:flutter/services.dart';

import '../domain/models/video_details.dart';
import '../domain/ports/video_details_engine_port.dart';
import 'youtube/watch_next_parser.dart';

/// Datos de un video: la petición la hace el lado nativo (`YouTubeWeb.kt`) y aquí se interpreta.
class NativeVideoDetailsEngine implements IVideoDetailsEngine {
  static const MethodChannel _channel = MethodChannel('io.github.jesusc1755.argos/engine');

  @override
  Future<VideoDetails> details(String videoId) async {
    final json = await _channel.invokeMethod<String>('watchNext', {'videoId': videoId});
    final details = WatchNextParser.parse(jsonDecode(json ?? '{}') as Map<String, dynamic>);
    if (details == null) throw const FormatException('No se pudieron leer los datos del video');
    return details;
  }
}
