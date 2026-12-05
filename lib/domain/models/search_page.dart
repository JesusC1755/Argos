import 'video_summary.dart';

/// Una página de resultados; [nextToken] es null en la última.
class SearchPage {
  final List<VideoSummary> items;
  final String? nextToken;

  const SearchPage({required this.items, this.nextToken});
}
