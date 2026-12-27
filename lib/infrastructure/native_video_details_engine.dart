import 'dart:convert';

import '../domain/models/search_page.dart';
import '../domain/models/video_details.dart';
import '../domain/ports/video_details_engine_port.dart';
import 'engine_channel.dart';
import 'storage/video_page_cache.dart';
import 'youtube/watch_next_parser.dart';

/// Datos de un video: la petición la hace el lado nativo (`YouTubeWeb.kt`) y aquí se interpreta.
class NativeVideoDetailsEngine implements IVideoDetailsEngine {
  final VideoPageCache _cache;

  NativeVideoDetailsEngine(this._cache);

  @override
  Future<VideoDetails?> cachedDetails(String videoId) async {
    final json = await _cache.read(videoId, VideoPageSection.details);
    return json == null ? null : WatchNextParser.parse(json);
  }

  @override
  Future<VideoDetails> details(String videoId) async {
    final json = await _request('watchNext', {'videoId': videoId});
    final details = WatchNextParser.parse(json);
    if (details == null) throw const FormatException('No se pudieron leer los datos del video');
    await _cache.write(videoId, VideoPageSection.details, json);
    return details;
  }

  @override
  Future<SearchPage> moreRelated(String token) async =>
      WatchNextParser.parseMore(await _request('watchMore', {'token': token}));

  Future<Map<String, dynamic>> _request(String method, Map<String, String> arguments) async {
    final json = await engineChannel.invokeMethod<String>(method, arguments);
    return jsonDecode(json ?? '{}') as Map<String, dynamic>;
  }
}
