import '../models/comment.dart';

abstract class ICommentsEngine {
  /// La página de comentarios que corresponde al [token]: el de [VideoDetails.commentsToken] para
  /// la primera y el de la página anterior para las siguientes.
  Future<CommentsPage> page(String token);
}
