import '../../domain/models/search_page.dart';
import '../../domain/models/video_summary.dart';

/// Convierte el JSON de `YouTubeSearch.kt` en un [SearchPage]. Busca los renderers por nombre en
/// todo el árbol, y no por su ruta, para tolerar cambios de estructura de YouTube.
class SearchResultParser {
  static SearchPage parse(Map<String, dynamic> json) {
    final videos = <Map>[];
    _collect(json, 'videoRenderer', videos);
    final continuations = <Map>[];
    _collect(json, 'continuationItemRenderer', continuations);

    final items = <VideoSummary>[];
    for (final video in videos) {
      final summary = _toSummary(video);
      if (summary != null) items.add(summary);
    }
    return SearchPage(items: items, nextToken: _token(continuations));
  }

  /// Duración de un texto `3:18` o `1:02:03`; null si no tiene ese formato.
  static Duration? parseDuration(String? text) {
    if (text == null) return null;
    final parts = text.trim().split(':').map(int.tryParse).toList();
    if (parts.isEmpty || parts.length > 3 || parts.contains(null)) return null;
    final numbers = parts.cast<int>().reversed.toList();
    return Duration(seconds: numbers[0], minutes: numbers.length > 1 ? numbers[1] : 0, hours: numbers.length > 2 ? numbers[2] : 0);
  }

  /// Los directos y estrenos no traen duración y se descartan: no se pueden descargar.
  static VideoSummary? _toSummary(Map video) {
    final id = video['videoId'];
    final duration = parseDuration(_text(video['lengthText']));
    final title = _text(video['title']);
    if (id is! String || duration == null || title == null) return null;

    final thumbnails = (video['thumbnail']?['thumbnails'] as List?) ?? const [];
    return VideoSummary(
      id: id,
      title: title,
      channel: _text(video['ownerText']) ?? _text(video['longBylineText']) ?? '',
      duration: duration,
      viewsText: _text(video['shortViewCountText']) ?? _text(video['viewCountText']),
      publishedText: _text(video['publishedTimeText']),
      thumbnailUrl: thumbnails.isEmpty ? null : thumbnails.last['url'] as String?,
    );
  }

  /// El token de "cargar más" es el del bloque `continuationItemRenderer`: la página trae otros
  /// `continuationCommand` (filtros, menús) que no sirven para paginar.
  static String? _token(List<Map> continuations) {
    for (final c in continuations) {
      final token = c['continuationEndpoint']?['continuationCommand']?['token'];
      if (token is String && token.isNotEmpty) return token;
    }
    return null;
  }

  /// Texto de un campo de YouTube: `simpleText` o las `runs` unidas.
  static String? _text(Object? field) {
    if (field is! Map) return null;
    final simple = field['simpleText'];
    if (simple is String) return simple;
    final runs = field['runs'];
    if (runs is List) return runs.map((r) => r is Map ? r['text'] ?? '' : '').join();
    return null;
  }

  static void _collect(Object? node, String key, List<Map> out) {
    if (node is Map) {
      node.forEach((k, v) => k == key && v is Map ? out.add(v) : _collect(v, key, out));
    } else if (node is List) {
      for (final v in node) {
        _collect(v, key, out);
      }
    }
  }
}
