import '../../domain/models/comment.dart';
import 'youtube_json.dart';

/// Convierte una respuesta de `next` con la continuación de los comentarios en una [CommentsPage].
///
/// YouTube separa el orden de los comentarios de su contenido: los hilos (`commentThreadRenderer`)
/// solo traen la clave de cada comentario, y el autor, el texto y los «me gusta» van aparte, en las
/// entidades de `frameworkUpdates`. Un hilo cuya entidad no llegó se descarta.
class CommentsParser {
  static CommentsPage parse(Map<String, dynamic> json) {
    final entities = _entities(json);
    final lists = [
      ...YouTubeJson.collect(json, 'reloadContinuationItemsCommand'),
      ...YouTubeJson.collect(json, 'appendContinuationItemsAction'),
    ].map((command) => command['continuationItems']).whereType<List>().toList();

    final comments = <Comment>[];
    String? nextToken;
    String? countText;
    for (final items in lists) {
      for (final item in items) {
        if (item is! Map) continue;
        final thread = item['commentThreadRenderer'];
        final header = item['commentsHeaderRenderer'];
        final more = item['continuationItemRenderer'];
        if (thread is Map) {
          final key = YouTubeJson.at(thread, ['commentViewModel', 'commentViewModel', 'commentKey']);
          if (_toComment(entities[key]) case final comment?) comments.add(comment);
        } else if (header is Map) {
          countText = YouTubeJson.plainText(header['countText']);
        } else if (more is Map) {
          // Solo cuenta el de la lista: los de dentro de cada hilo piden sus respuestas.
          nextToken = YouTubeJson.nextToken(item);
        }
      }
    }
    return CommentsPage(comments: comments, nextToken: nextToken, countText: countText);
  }

  /// Los `commentEntityPayload` de la respuesta, por su clave.
  static Map<String, Map> _entities(Map<String, dynamic> json) {
    final mutations = YouTubeJson.at(json, ['frameworkUpdates', 'entityBatchUpdate', 'mutations']);
    return {
      if (mutations is List)
        for (final mutation in mutations)
          if (YouTubeJson.at(mutation, ['payload', 'commentEntityPayload']) case final Map payload)
            if (payload['key'] case final String key) key: payload,
    };
  }

  /// Un contador de la barra del comentario como texto limpio; vacío si falta.
  static String _plain(Object? value) => value is String ? YouTubeJson.plain(value) : '';

  static Comment? _toComment(Map? entity) {
    if (entity == null) return null;
    final properties = entity['properties'];
    final id = YouTubeJson.at(properties, ['commentId']);
    final text = YouTubeJson.at(properties, ['content', 'content']);
    final author = YouTubeJson.at(entity, ['author', 'displayName']);
    if (id is! String || text is! String || author is! String) return null;

    final likes = _plain(YouTubeJson.at(entity, ['toolbar', 'likeCountNotliked']));
    final replies = _plain(YouTubeJson.at(entity, ['toolbar', 'replyCount']));
    final avatar = YouTubeJson.at(entity, ['author', 'avatarThumbnailUrl']);
    final published = YouTubeJson.at(properties, ['publishedTime']);
    return Comment(
      id: id,
      author: author,
      avatarUrl: avatar is String ? avatar : null,
      text: text,
      publishedText: published is String ? published : null,
      likesText: likes.isEmpty ? null : likes,
      replyCountText: replies.isEmpty || replies == '0' ? null : replies,
      isCreator: YouTubeJson.at(entity, ['author', 'isCreator']) == true,
    );
  }
}
