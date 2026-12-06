import '../../domain/models/channel_info.dart';
import 'lockup_video.dart';
import 'youtube_json.dart';

/// Lee el canal que YouTube destaca al principio de una búsqueda («shakira», «luisito comunica»).
/// Hay dos formatos según el canal: la tarjeta oficial de los artistas verificados
/// (`officialCardViewModel`) y el canal clásico (`channelRenderer`). Solo cuenta si es lo primero
/// de los resultados: un canal más abajo es un resultado cualquiera.
class ChannelCardParser {
  /// Null si la búsqueda no empieza por un canal.
  static ChannelInfo? parse(Map<String, dynamic> json) {
    final section = YouTubeJson.collect(json, 'itemSectionRenderer').firstOrNull;
    final first = YouTubeJson.at(section, ['contents', 0]);
    if (first is! Map) return null;
    final card = first['officialCardViewModel'];
    if (card is Map) return _fromOfficialCard(card);
    final channel = first['channelRenderer'];
    return channel is Map ? _fromChannelRenderer(channel) : null;
  }

  static ChannelInfo? _fromOfficialCard(Map card) {
    // La tarjeta también trae canales relacionados: solo vale lo de su cabecera.
    final header = YouTubeJson.at(card, ['header', 'pageHeaderViewModel']);
    final name = YouTubeJson.at(header, ['title', 'dynamicTextViewModel', 'text', 'content']);
    final id = _headerChannelId(header);
    if (name is! String || name.isEmpty || id == null) return null;

    final rows = YouTubeJson.at(header, ['metadata', 'contentMetadataViewModel', 'metadataRows']);
    final texts = [
      if (rows is List)
        for (final row in rows)
          for (final part in (YouTubeJson.at(row, ['metadataParts']) as List? ?? const []))
            if (YouTubeJson.at(part, ['text', 'content']) case final String text) text,
    ];
    return _build(
      id: id,
      name: name,
      avatarUrl: LockupVideo.lastUrl(YouTubeJson.at(header, ['image', 'contentPreviewImageViewModel', 'image', 'sources'])),
      rawTexts: texts,
    );
  }

  static ChannelInfo? _fromChannelRenderer(Map channel) {
    final id = channel['channelId'];
    final name = YouTubeJson.text(channel['title']);
    if (id is! String || !id.startsWith('UC') || name == null || name.isEmpty) return null;

    final path = YouTubeJson.at(channel, ['navigationEndpoint', 'browseEndpoint', 'canonicalBaseUrl']);
    return _build(
      id: id,
      name: name,
      avatarUrl: _https(LockupVideo.lastUrl(YouTubeJson.at(channel, ['thumbnail', 'thumbnails']))),
      // YouTube pone el @handle en el campo de suscriptores y los suscriptores en el de videos.
      rawTexts: [
        YouTubeJson.text(channel['subscriberCountText']),
        YouTubeJson.text(channel['videoCountText']),
        if (path is String && path.startsWith('/@')) path.substring(1),
      ].whereType<String>().toList(),
    );
  }

  /// El id del canal de la cabecera: el del botón Suscribirse o, si falta, el del enlace al canal.
  static String? _headerChannelId(Object? header) {
    for (final endpoint in YouTubeJson.collect(header, 'subscribeEndpoint')) {
      final id = YouTubeJson.at(endpoint, ['channelIds', 0]);
      if (id is String && id.startsWith('UC')) return id;
    }
    for (final endpoint in YouTubeJson.collect(header, 'browseEndpoint')) {
      final id = endpoint['browseId'];
      if (id is String && id.startsWith('UC')) return id;
    }
    return null;
  }

  /// Reparte los textos sueltos por su contenido, porque su campo no es de fiar: `@handle`,
  /// «… suscriptores» y «… vídeos». Los espacios de no separación que usa YouTube pasan a normales.
  static ChannelInfo _build({required String id, required String name, required String? avatarUrl, required List<String> rawTexts}) {
    final texts = [for (final text in rawTexts) text.replaceAll(RegExp('[\u00a0\u202f]'), ' ').trim()];
    String? firstWhere(bool Function(String) test) => texts.where(test).firstOrNull;
    return ChannelInfo(
      id: id,
      name: name,
      avatarUrl: avatarUrl,
      handle: firstWhere((t) => t.startsWith('@')),
      subscribersText: firstWhere((t) => t.toLowerCase().contains('suscriptor')),
      videoCountText: firstWhere((t) => RegExp(r'v[ií]deos?\b', caseSensitive: false).hasMatch(t)),
    );
  }

  /// Las miniaturas del canal clásico vienen sin protocolo (`//yt3…`).
  static String? _https(String? url) => url != null && url.startsWith('//') ? 'https:$url' : url;
}
