import 'youtube_json.dart';

/// Piezas comunes de un `lockupViewModel` de video (lista de un canal, videos relacionados).
class LockupVideo {
  /// El lockup es un video (y no una lista de reproducción, un canal u otro contenido).
  static bool isVideo(Map lockup) => lockup['contentType'] == 'LOCKUP_CONTENT_TYPE_VIDEO';

  static String? title(Map lockup) {
    final title = YouTubeJson.at(lockup, ['metadata', 'lockupMetadataViewModel', 'title', 'content']);
    return title is String ? title : null;
  }

  /// La duración está en una insignia de la miniatura (`3:18`); los directos no la tienen.
  static Duration? duration(Map lockup) {
    for (final badge in YouTubeJson.collect(lockup, 'thumbnailBadgeViewModel')) {
      final duration = YouTubeJson.parseDuration(badge['text'] as String?);
      if (duration != null) return duration;
    }
    return null;
  }

  /// El id del canal (`UC…`) del video, que cuelga de su fila de metadatos.
  static String? channelId(Map lockup) {
    for (final endpoint in YouTubeJson.collect(lockup, 'browseEndpoint')) {
      final id = endpoint['browseId'];
      if (id is String && id.startsWith('UC')) return id;
    }
    return null;
  }

  static String? thumbnailUrl(Map lockup) =>
      lastUrl(YouTubeJson.at(lockup, ['contentImage', 'thumbnailViewModel', 'image', 'sources']));

  /// Los textos de la fila [row] de metadatos (canal; vistas y fecha…). Con `accessibilityLabel`
  /// se prefiere esa versión, que dice la unidad («86 visualizaciones» en vez de «86»).
  static List<String> rowTexts(Map lockup, int row, {bool preferLabels = false}) {
    final parts = YouTubeJson.at(
      lockup,
      ['metadata', 'lockupMetadataViewModel', 'metadata', 'contentMetadataViewModel', 'metadataRows', row, 'metadataParts'],
    );
    return [
      if (parts is List)
        for (final part in parts)
          if ((preferLabels ? YouTubeJson.at(part, ['accessibilityLabel']) : null) ?? YouTubeJson.at(part, ['text', 'content']) case final String text) text,
    ];
  }

  /// URL de la última (la más grande) de una lista de fuentes de imagen.
  static String? lastUrl(Object? sources) {
    if (sources is! List || sources.isEmpty) return null;
    final url = YouTubeJson.at(sources.last, ['url']);
    return url is String ? url : null;
  }
}
