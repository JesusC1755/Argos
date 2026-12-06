import '../../domain/models/video_description.dart';
import 'youtube_json.dart';

/// Lee la descripción de un video de la respuesta de `YouTubeWeb.watchNext`: el texto con sus
/// enlaces, los hashtags del título y los datos de la cabecera (me gusta, vistas, fecha).
class DescriptionParser {
  /// Null si el video no tiene descripción ni datos que enseñar.
  static VideoDescription? parse(Map<String, dynamic> json) {
    final secondary = YouTubeJson.collect(json, 'videoSecondaryInfoRenderer').firstOrNull;
    final attributed = YouTubeJson.at(secondary, ['attributedDescription']);
    final content = attributed is Map ? attributed['content'] : null;
    final text = content is String ? content.trim() : '';
    final facts = _facts(YouTubeJson.collect(json, 'videoDescriptionHeaderRenderer').firstOrNull);
    if (text.isEmpty && facts.isEmpty) return null;

    final primary = YouTubeJson.collect(json, 'videoPrimaryInfoRenderer').firstOrNull;
    return VideoDescription(
      text: text,
      spans: attributed is Map && content is String ? _spans(attributed, content, text) : const [],
      hashtags: _hashtags(primary),
      facts: facts,
      viewsText: YouTubeJson.text(YouTubeJson.at(primary, ['viewCount', 'videoViewCountRenderer', 'viewCount'])),
      publishedText: YouTubeJson.text(primary?['relativeDateText']),
    );
  }

  /// Los hashtags que YouTube pone sobre el título (a veces con espacios de ancho cero).
  static List<String> _hashtags(Map? primary) {
    final runs = YouTubeJson.at(primary, ['superTitleLink', 'runs']);
    return [
      if (runs is List)
        for (final run in runs)
          if (run is Map && run['text'] is String) ...[
            if (_clean(run['text'] as String).startsWith('#')) _clean(run['text'] as String),
          ],
    ];
  }

  static String _clean(String text) => text.replaceAll('\u200b', '').trim();

  /// Me gusta, vistas y fecha (con los espacios de no separación de YouTube como espacios normales). En la fecha YouTube pone el día y el año en `value` y `label` según
  /// el video, así que se enseña siempre el día arriba y el año debajo (`24 oct` sobre `2009`).
  static List<DescriptionFact> _facts(Map? header) {
    final items = YouTubeJson.at(header, ['factoid']);
    if (items is! List) return const [];
    final facts = <DescriptionFact>[];
    for (final item in items) {
      final renderer = item is Map
          ? item['factoidRenderer'] ?? YouTubeJson.at(item, ['viewCountFactoidRenderer', 'factoid', 'factoidRenderer'])
          : null;
      if (renderer is! Map) continue;
      final value = YouTubeJson.text(renderer['value'])?.replaceAll('\u00a0', ' ');
      final label = YouTubeJson.text(renderer['label'])?.replaceAll('\u00a0', ' ');
      if (value == null || label == null || value.isEmpty || label.isEmpty) continue;
      final isDate = renderer['position'] == 'FACTOID_POSITION_LAST';
      final yearFirst = isDate && RegExp(r'^\d{4}$').hasMatch(value);
      facts.add(DescriptionFact(title: yearFirst ? label : value, caption: yearFirst ? value : label));
    }
    return facts;
  }

  /// Las partes tocables. YouTube da sus posiciones sobre el texto original, así que se ajustan
  /// si el texto se recortó, y se descartan las que quedan fuera.
  static List<DescriptionSpan> _spans(Map attributed, String original, String text) {
    final runs = attributed['commandRuns'];
    if (runs is! List) return const [];
    final offset = original.indexOf(text);
    final spans = <DescriptionSpan>[];
    for (final run in runs) {
      if (run is! Map || run['startIndex'] is! int || run['length'] is! int) continue;
      var start = (run['startIndex'] as int) - offset;
      var end = start + (run['length'] as int);
      if (start < 0 || end > text.length) continue;
      while (end > start && text[end - 1].trim().isEmpty) {
        end--;
      }
      if (end <= start) continue;
      final span = _toSpan(YouTubeJson.at(run, ['onTap', 'innertubeCommand']), start, end, text.substring(start, end));
      if (span != null) spans.add(span);
    }
    return spans;
  }

  static DescriptionSpan? _toSpan(Object? command, int start, int end, String label) {
    if (command is! Map) return null;
    final watch = command['watchEndpoint'];
    if (watch is Map) {
      final time = YouTubeJson.parseDuration(label);
      if (time != null) {
        final seconds = watch['startTimeSeconds'];
        return DescriptionSpan(
          start: start,
          end: end,
          kind: DescriptionSpanKind.timestamp,
          time: seconds is num ? Duration(seconds: seconds.toInt()) : time,
        );
      }
      final id = watch['videoId'];
      return id is String ? DescriptionSpan(start: start, end: end, kind: DescriptionSpanKind.link, url: 'https://www.youtube.com/watch?v=$id') : null;
    }
    final url = YouTubeJson.at(command, ['urlEndpoint', 'url']);
    if (url is String) return DescriptionSpan(start: start, end: end, kind: DescriptionSpanKind.link, url: externalUrl(url));
    final browseId = YouTubeJson.at(command, ['browseEndpoint', 'browseId']);
    if (browseId is! String) return null;
    if (browseId.startsWith('UC')) return DescriptionSpan(start: start, end: end, kind: DescriptionSpanKind.channel, channelId: browseId);
    if (browseId == 'FEhashtag') return DescriptionSpan(start: start, end: end, kind: DescriptionSpanKind.hashtag);
    return null;
  }

  /// Los enlaces de la descripción pasan por una redirección de YouTube; se abre el destino real.
  static String externalUrl(String url) {
    final uri = Uri.tryParse(url);
    if (uri != null && uri.host.endsWith('youtube.com') && uri.path == '/redirect') {
      final target = uri.queryParameters['q'];
      if (target != null && target.isNotEmpty) return target;
    }
    return url;
  }
}
