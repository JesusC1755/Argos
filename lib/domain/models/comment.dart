/// Un comentario de un video, tal como lo muestra YouTube (los números ya vienen como texto: «74 K»).
class Comment {
  final String id;
  final String author;
  final String? avatarUrl;
  final String text;

  /// «hace 7 años».
  final String? publishedText;
  final String? likesText;

  /// Cuántas respuestas tiene, como texto («746»); null si no tiene.
  final String? replyCountText;

  /// Lo escribió el dueño del canal.
  final bool isCreator;

  const Comment({
    required this.id,
    required this.author,
    this.avatarUrl,
    required this.text,
    this.publishedText,
    this.likesText,
    this.replyCountText,
    this.isCreator = false,
  });
}

/// Una página de comentarios; [nextToken] es null en la última. [countText] es el total que
/// anuncia YouTube («2.463.137 comentarios») y solo viene en la primera página.
class CommentsPage {
  final List<Comment> comments;
  final String? nextToken;
  final String? countText;

  const CommentsPage({required this.comments, this.nextToken, this.countText});
}
