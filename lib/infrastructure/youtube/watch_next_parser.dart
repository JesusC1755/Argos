import '../../domain/models/channel_info.dart';
import '../../domain/models/video_details.dart';
import 'youtube_json.dart';

/// Convierte la respuesta de `YouTubeWeb.watchNext` en los datos del video.
class WatchNextParser {
  /// Null si la respuesta no trae el canal.
  static VideoDetails? parse(Map<String, dynamic> json) {
    final channel = _channel(_owner(json));
    return channel == null ? null : VideoDetails(channel: channel);
  }

  /// El dueño del video: el que cuelga de la información secundaria; si YouTube cambia la ruta,
  /// el primero que aparezca.
  static Map? _owner(Map<String, dynamic> json) {
    final secondary = YouTubeJson.collect(json, 'videoSecondaryInfoRenderer').firstOrNull;
    final owner = YouTubeJson.at(secondary, ['owner', 'videoOwnerRenderer']);
    return owner is Map ? owner : YouTubeJson.collect(json, 'videoOwnerRenderer').firstOrNull;
  }

  static ChannelInfo? _channel(Map? owner) {
    if (owner == null) return null;
    final name = YouTubeJson.text(owner['title']);
    final endpoint = YouTubeJson.at(owner, ['navigationEndpoint', 'browseEndpoint']);
    final id = YouTubeJson.at(endpoint, ['browseId']);
    if (name == null || name.isEmpty || id is! String || id.isEmpty) return null;

    final path = YouTubeJson.at(endpoint, ['canonicalBaseUrl']);
    final avatars = YouTubeJson.at(owner, ['thumbnail', 'thumbnails']);
    return ChannelInfo(
      id: id,
      name: name,
      avatarUrl: avatars is List && avatars.isNotEmpty ? YouTubeJson.at(avatars.last, ['url']) as String? : null,
      handle: path is String && path.startsWith('/@') ? path.substring(1) : null,
      subscribersText: YouTubeJson.text(owner['subscriberCountText']),
    );
  }
}
