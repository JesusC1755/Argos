import 'channel_info.dart';
import 'video_description.dart';
import 'video_summary.dart';

/// Lo que YouTube cuenta de un video además de lo que ya trae su lista: su canal, su descripción y
/// los videos que recomienda a continuación, en el orden de YouTube.
class VideoDetails {
  final ChannelInfo channel;
  final List<VideoSummary> related;

  /// Token para pedir la página que sigue a [related]; null si no hay más.
  final String? relatedToken;

  /// Null si el video no tiene descripción.
  final VideoDescription? description;

  /// Token con el que pedir los comentarios; null si el video no los tiene.
  final String? commentsToken;

  /// Cuántos comentarios tiene, abreviado como lo muestra YouTube («2,4 M»).
  final String? commentsCountText;

  const VideoDetails({
    required this.channel,
    this.related = const [],
    this.relatedToken,
    this.description,
    this.commentsToken,
    this.commentsCountText,
  });
}
