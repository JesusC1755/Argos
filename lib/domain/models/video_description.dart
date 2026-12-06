/// Qué es un fragmento tocable del texto de la descripción.
enum DescriptionSpanKind {
  /// Marca de tiempo (`3:11`): salta a ese momento del video.
  timestamp,

  /// Enlace a una página web.
  link,

  /// Mención de un canal (`@canal`).
  channel,

  /// Hashtag del texto.
  hashtag,
}

/// Un trozo de la descripción que no es texto normal: [start] y [end] son posiciones del texto
/// (el fin no se incluye) y solo los campos que corresponden a su [kind] vienen rellenos.
class DescriptionSpan {
  final int start;
  final int end;
  final DescriptionSpanKind kind;

  /// Momento al que saltar ([DescriptionSpanKind.timestamp]).
  final Duration? time;

  /// Dirección a abrir ([DescriptionSpanKind.link]).
  final String? url;

  /// Canal a abrir ([DescriptionSpanKind.channel]).
  final String? channelId;

  const DescriptionSpan({required this.start, required this.end, required this.kind, this.time, this.url, this.channelId});
}

/// Un dato destacado de la cabecera de la descripción: `9,1 M` sobre `Me gusta`.
class DescriptionFact {
  final String title;
  final String caption;

  const DescriptionFact({required this.title, required this.caption});
}

/// La descripción de un video como la enseña YouTube: texto con partes tocables, hashtags y los
/// datos de la cabecera (me gusta, vistas y fecha, solo informativos).
class VideoDescription {
  final String text;
  final List<DescriptionSpan> spans;
  final List<String> hashtags;
  final List<DescriptionFact> facts;

  /// Vistas completas, p. ej. `1.844.120.627 visualizaciones`.
  final String? viewsText;

  /// Cuánto hace que se publicó, p. ej. `hace 17 años`.
  final String? publishedText;

  const VideoDescription({
    required this.text,
    this.spans = const [],
    this.hashtags = const [],
    this.facts = const [],
    this.viewsText,
    this.publishedText,
  });
}
