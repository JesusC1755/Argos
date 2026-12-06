/// Un video en una lista de resultados.
class VideoSummary {
  final String id;
  final String title;
  final String channel;

  /// Identificador del canal (`UC…`); null si YouTube no lo trajo.
  final String? channelId;
  final Duration duration;

  /// Texto de YouTube ya localizado, p. ej. `3,4 M de vistas` y `hace 3 días`.
  final String? viewsText;
  final String? publishedText;
  final String? thumbnailUrl;

  const VideoSummary({
    required this.id,
    required this.title,
    required this.channel,
    this.channelId,
    required this.duration,
    this.viewsText,
    this.publishedText,
    this.thumbnailUrl,
  });

  /// Enlace que entienden `YouTubeUrl` y el motor de análisis.
  String get url => 'https://www.youtube.com/watch?v=$id';

  /// Enlace corto que se comparte con otras personas.
  String get shareUrl => 'https://youtu.be/$id';
}
