import '../../domain/models/channel_info.dart';
import '../../domain/models/search_page.dart';
import '../../domain/models/video_summary.dart';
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
      avatarUrl: _lastUrl(avatars) ?? _lastUrl(YouTubeJson.at(metadata, ['avatar', 'thumbnails'])),
      handle: parts.where((p) => p.startsWith('@')).firstOrNull,
      subscribersText: parts.where((p) => p.contains('suscriptor')).firstOrNull,
    );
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
    if (lockup['contentType'] != 'LOCKUP_CONTENT_TYPE_VIDEO') return null;
    final id = lockup['contentId'];
    final title = YouTubeJson.at(lockup, ['metadata', 'lockupMetadataViewModel', 'title', 'content']);
    final duration = _duration(lockup);
    if (id is! String || title is! String || duration == null) return null;

    final row = YouTubeJson.at(lockup, ['metadata', 'lockupMetadataViewModel', 'metadata', 'contentMetadataViewModel', 'metadataRows', 0, 'metadataParts']);
    final details = [
      if (row is List)
        for (final part in row) YouTubeJson.at(part, ['text', 'content']) as String?,
    ];
    return VideoSummary(
      id: id,
      title: title,
      channel: channel.name,
      channelId: channel.id,
      duration: duration,
      viewsText: details.firstOrNull,
      publishedText: details.length > 1 ? details[1] : null,
      thumbnailUrl: _lastUrl(YouTubeJson.at(lockup, ['contentImage', 'thumbnailViewModel', 'image', 'sources'])),
    );
  }

  /// La duración está en una insignia de la miniatura (`3:18`).
  static Duration? _duration(Map lockup) {
    for (final badge in YouTubeJson.collect(lockup, 'thumbnailBadgeViewModel')) {
      final duration = YouTubeJson.parseDuration(badge['text'] as String?);
      if (duration != null) return duration;
    }
    return null;
  }

  static String? _lastUrl(Object? sources) {
    if (sources is! List || sources.isEmpty) return null;
    final url = YouTubeJson.at(sources.last, ['url']);
    return url is String ? url : null;
  }
}
