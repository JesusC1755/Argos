import '../../domain/models/channel_info.dart';
import '../../domain/models/search_page.dart';
import '../../domain/models/video_details.dart';
import '../../domain/models/video_summary.dart';
import 'description_parser.dart';
import 'lockup_video.dart';
import 'youtube_json.dart';

/// Convierte la respuesta de `YouTubeWeb.watchNext` en los datos del video: su canal, su descripción y los videos relacionados.
class WatchNextParser {
  /// Null si la respuesta no trae el canal.
  static VideoDetails? parse(Map<String, dynamic> json) {
    final channel = _channel(_owner(json));
    if (channel == null) return null;
    final column = YouTubeJson.collect(json, 'secondaryResults').firstOrNull;
    return VideoDetails(
      channel: channel,
      related: _videos(column),
      relatedToken: YouTubeJson.nextToken(column),
      description: DescriptionParser.parse(json),
      commentsToken: _commentsToken(json),
      commentsCountText: _commentsCount(json),
    );
  }

  /// El token de la sección de comentarios; null si el video no tiene (comentarios desactivados).
  static String? _commentsToken(Map<String, dynamic> json) {
    for (final section in YouTubeJson.collect(json, 'itemSectionRenderer')) {
      if (section['sectionIdentifier'] == 'comment-item-section') return YouTubeJson.nextToken(section);
    }
    return null;
  }

  /// El contador de comentarios que YouTube pone en la cabecera del panel de comentarios.
  static String? _commentsCount(Map<String, dynamic> json) {
    for (final panel in YouTubeJson.collect(json, 'engagementPanelSectionListRenderer')) {
      if (panel['panelIdentifier'] != 'engagement-panel-comments-section') continue;
      return YouTubeJson.plainText(
          YouTubeJson.at(panel, ['header', 'engagementPanelTitleHeaderRenderer', 'contextualInfo']));
    }
    return null;
  }

  /// Una página siguiente de recomendados, la respuesta de `next` con un token de continuación.
  static SearchPage parseMore(Map<String, dynamic> json) {
    final items = YouTubeJson.collect(json, 'appendContinuationItemsAction').firstOrNull;
    return SearchPage(items: _videos(items), nextToken: YouTubeJson.nextToken(items));
  }

  /// Los videos que hay dentro de [node]. Se descartan los directos, estrenos y todo lo que no es
  /// un video (listas, mixes, canales).
  static List<VideoSummary> _videos(Object? node) => [
        for (final lockup in YouTubeJson.collect(node, 'lockupViewModel'))
          if (_toSummary(lockup) case final video?) video,
      ];

  static VideoSummary? _toSummary(Map lockup) {
    if (!LockupVideo.isVideo(lockup)) return null;
    final id = lockup['contentId'];
    final title = LockupVideo.title(lockup);
    final duration = LockupVideo.duration(lockup);
    if (id is! String || title == null || duration == null) return null;

    final channel = LockupVideo.rowTexts(lockup, 0);
    // Las vistas se leen con su unidad («86 visualizaciones», no «86»); la fecha ya es clara.
    final views = LockupVideo.rowTexts(lockup, 1, preferLabels: true);
    final published = LockupVideo.rowTexts(lockup, 1);
    return VideoSummary(
      id: id,
      title: title,
      channel: channel.firstOrNull ?? '',
      channelId: LockupVideo.channelId(lockup),
      duration: duration,
      viewsText: views.firstOrNull,
      publishedText: published.length > 1 ? published[1] : null,
      thumbnailUrl: LockupVideo.thumbnailUrl(lockup),
    );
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
