import '../../domain/models/search_page.dart';
import '../../domain/models/video_summary.dart';
import 'channel_card_parser.dart';
import 'youtube_json.dart';

/// Convierte el JSON de `YouTubeWeb.kt` (búsqueda) en un [SearchPage], con el canal destacado si
/// la búsqueda empieza por uno.
class SearchResultParser {
  static SearchPage parse(Map<String, dynamic> json) {
    final items = <VideoSummary>[];
    for (final video in YouTubeJson.collect(json, 'videoRenderer')) {
      final summary = _toSummary(video);
      if (summary != null) items.add(summary);
    }
    return SearchPage(items: items, nextToken: YouTubeJson.nextToken(json), featuredChannel: ChannelCardParser.parse(json));
  }

  /// Los directos y estrenos no traen duración y se descartan: no se pueden descargar.
  static VideoSummary? _toSummary(Map video) {
    final id = video['videoId'];
    final duration = YouTubeJson.parseDuration(YouTubeJson.text(video['lengthText']));
    final title = YouTubeJson.text(video['title']);
    if (id is! String || duration == null || title == null) return null;

    final thumbnails = (video['thumbnail']?['thumbnails'] as List?) ?? const [];
    return VideoSummary(
      id: id,
      title: title,
      channel: YouTubeJson.text(video['ownerText']) ?? YouTubeJson.text(video['longBylineText']) ?? '',
      channelId: _channelId(video),
      duration: duration,
      viewsText: YouTubeJson.text(video['shortViewCountText']) ?? YouTubeJson.text(video['viewCountText']),
      publishedText: YouTubeJson.text(video['publishedTimeText']),
      thumbnailUrl: thumbnails.isEmpty ? null : thumbnails.last['url'] as String?,
    );
  }

  static String? _channelId(Map video) {
    final id = YouTubeJson.at(video, ['ownerText', 'runs', 0, 'navigationEndpoint', 'browseEndpoint', 'browseId']);
    return id is String ? id : null;
  }
}
