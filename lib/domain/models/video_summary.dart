/// Un video en una lista de resultados.
class VideoSummary {
  final String id;
  final String title;
  final String channel;
  final Duration duration;

  /// Texto de YouTube ya localizado, p. ej. `3,4 M de vistas` y `hace 3 días`.
  final String? viewsText;
  final String? publishedText;
  final String? thumbnailUrl;

  const VideoSummary({
    required this.id,
    required this.title,
    required this.channel,
    required this.duration,
    this.viewsText,
    this.publishedText,
    this.thumbnailUrl,
  });

  /// Enlace que entienden `YouTubeUrl` y el motor de análisis.
  String get url => 'https://www.youtube.com/watch?v=$id';
}
