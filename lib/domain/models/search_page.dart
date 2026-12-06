import 'channel_info.dart';
import 'video_summary.dart';

/// Una página de resultados; [nextToken] es null en la última.
class SearchPage {
  final List<VideoSummary> items;
  final String? nextToken;

  /// El canal que YouTube pone al principio de la búsqueda de un artista o creador; solo viene
  /// en la primera página y cuando la búsqueda es de un canal.
  final ChannelInfo? featuredChannel;

  const SearchPage({required this.items, this.nextToken, this.featuredChannel});
}
