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

  const VideoDetails({required this.channel, this.related = const [], this.relatedToken, this.description});
}
