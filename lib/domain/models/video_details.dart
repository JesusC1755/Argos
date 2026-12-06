import 'channel_info.dart';
import 'video_summary.dart';

/// Lo que YouTube cuenta de un video además de lo que ya trae su lista: su canal y los videos
/// que recomienda a continuación, en el orden de YouTube.
class VideoDetails {
  final ChannelInfo channel;
  final List<VideoSummary> related;

  const VideoDetails({required this.channel, this.related = const []});
}
