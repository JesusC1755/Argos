import '../models/comment.dart';

abstract class ICommentsEngine {
  /// Primera página disponible en el dispositivo, sin consultar YouTube.
  Future<CommentsPage?> cachedFirstPage(String videoId);

  /// Primera página del video, que se guarda para volver a consultarla en local.
  Future<CommentsPage> firstPage(String videoId, String token);

  /// Siguiente página de comentarios.
  Future<CommentsPage> page(String token);
}
