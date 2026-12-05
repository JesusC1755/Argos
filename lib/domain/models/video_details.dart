import 'channel_info.dart';

/// Lo que YouTube cuenta de un video además de lo que ya trae su lista: de momento, su canal.
class VideoDetails {
  final ChannelInfo channel;

  const VideoDetails({required this.channel});
}
