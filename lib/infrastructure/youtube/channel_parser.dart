import '../../domain/models/channel_info.dart';
import '../../domain/models/search_page.dart';
import '../../domain/models/video_summary.dart';
import 'lockup_video.dart';
import 'youtube_json.dart';

/// Convierte el JSON de `YouTubeWeb.kt` (pestaña Videos de un canal) en la cabecera y las páginas
/// de videos. Los videos de un canal no repiten el nombre del canal: se toma de la cabecera.
class ChannelParser {
  /// Cabecera del canal [channelId]; si no se puede leer el nombre, devuelve null.
  static ChannelInfo? parseHeader(Map<String, dynamic> json, String channelId) {
    final header = YouTubeJson.collect(json, 'pageHeaderViewModel').firstOrNull;
    final metadata = YouTubeJson.collect(json, 'channelMetadataRenderer').firstOrNull;

    final name = YouTubeJson.at(header, ['title', 'dynamicTextViewModel', 'text', 'content']) ?? metadata?['title'];
    if (name is! String || name.isEmpty) return null;

    final rows = YouTubeJson.at(header, ['metadata', 'contentMetadataViewModel', 'metadataRows']);
    final parts = <String>[
      if (rows is List)
        for (final row in rows)
          for (final part in (YouTubeJson.at(row, ['metadataParts']) as List? ?? const []))
            if (YouTubeJson.at(part, ['text', 'content']) case final String text) text,
    ];

    final avatars = YouTubeJson.at(header, ['image', 'decoratedAvatarViewModel', 'avatar', 'avatarViewModel', 'image', 'sources']);
    return ChannelInfo(
      id: channelId,
      name: name,
      avatarUrl: LockupVideo.lastUrl(avatars) ?? LockupVideo.lastUrl(YouTubeJson.at(metadata, ['avatar', 'thumbnails'])),
      handle: parts.where((p) => p.startsWith('@')).firstOrNull,
      subscribersText: parts.where((p) => p.contains('suscriptor')).firstOrNull,
    );
  }

  /// YouTube responde con un aviso de error y sin cabecera: el canal fue borrado o cerrado
  /// («Este canal no existe.»). Otros fallos (red, límite de peticiones) no traen ese aviso.
  static bool isUnavailable(Map<String, dynamic> json) {
    final hasHeader = YouTubeJson.collect(json, 'pageHeaderViewModel').isNotEmpty ||
        YouTubeJson.collect(json, 'channelMetadataRenderer').isNotEmpty;
    return !hasHeader && YouTubeJson.collect(json, 'alertRenderer').any((alert) => alert['type'] == 'ERROR');
  }

  /// Videos de una página de [channel]. Se descartan los directos y estrenos (sin duración).
  static SearchPage parseVideos(Map<String, dynamic> json, ChannelInfo channel) {
    final items = <VideoSummary>[];
    for (final lockup in YouTubeJson.collect(json, 'lockupViewModel')) {
      final summary = _toSummary(lockup, channel);
      if (summary != null) items.add(summary);
    }
    return SearchPage(items: items, nextToken: YouTubeJson.nextToken(json));
  }

  static VideoSummary? _toSummary(Map lockup, ChannelInfo channel) {
    if (!LockupVideo.isVideo(lockup)) return null;
    final id = lockup['contentId'];
    final title = LockupVideo.title(lockup);
    final duration = LockupVideo.duration(lockup);
    if (id is! String || title == null || duration == null) return null;

    final details = LockupVideo.rowTexts(lockup, 0);
    return VideoSummary(
      id: id,
      title: title,
      channel: channel.name,
      channelId: channel.id,
      duration: duration,
      viewsText: details.firstOrNull,
      publishedText: details.length > 1 ? details[1] : null,
      thumbnailUrl: LockupVideo.thumbnailUrl(lockup),
    );
  }
}
