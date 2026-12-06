import 'dart:convert';

import '../domain/models/comment.dart';
import '../domain/ports/comments_engine_port.dart';
import 'engine_channel.dart';
import 'youtube/comments_parser.dart';

/// Comentarios de un video: la petición la hace el lado nativo (`YouTubeWeb.kt`, la misma
/// continuación de `next` que usan los relacionados) y aquí se interpreta.
class NativeCommentsEngine implements ICommentsEngine {
  @override
  Future<CommentsPage> page(String token) async {
    final json = await engineChannel.invokeMethod<String>('watchMore', {'token': token});
    return CommentsParser.parse(jsonDecode(json ?? '{}') as Map<String, dynamic>);
  }
}
