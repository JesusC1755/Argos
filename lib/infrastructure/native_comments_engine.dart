import 'dart:convert';

import '../domain/models/comment.dart';
import '../domain/ports/comments_engine_port.dart';
import 'engine_channel.dart';
import 'storage/video_page_cache.dart';
import 'youtube/comments_parser.dart';

/// Comentarios de un video: la petición la hace el lado nativo (`YouTubeWeb.kt`, la misma
/// continuación de `next` que usan los relacionados) y aquí se interpreta.
class NativeCommentsEngine implements ICommentsEngine {
  final VideoPageCache _cache;

  NativeCommentsEngine(this._cache);

  @override
  Future<CommentsPage?> cachedFirstPage(String videoId) async {
    final json = await _cache.read(videoId, VideoPageSection.firstComments);
    return json == null ? null : CommentsParser.parse(json);
  }

  @override
  Future<CommentsPage> firstPage(String videoId, String token) async {
    final json = await _request(token);
    final page = CommentsParser.parse(json);
    if (page.comments.isNotEmpty) {
      await _cache.write(videoId, VideoPageSection.firstComments, json);
    }
    return page;
  }

  @override
  Future<CommentsPage> page(String token) async => CommentsParser.parse(await _request(token));

  Future<Map<String, dynamic>> _request(String token) async {
    final json = await engineChannel.invokeMethod<String>('watchMore', {'token': token});
    return jsonDecode(json ?? '{}') as Map<String, dynamic>;
  }
}
