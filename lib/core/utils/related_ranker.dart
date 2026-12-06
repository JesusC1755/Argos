import '../../domain/models/video_summary.dart';
import 'query_channel_matcher.dart';

/// Reordena los videos que YouTube recomienda según lo que le gusta a quien los ve, sin descartar
/// ninguno: sube los de canales suscritos, los de canales que ya ha visto y los que casan con sus
/// búsquedas recientes, y manda los ya vistos al final. Con la misma puntuación se conserva el
/// orden de YouTube.
class RelatedRanker {
  /// Lo que pesa cada señal; estar suscrito vale más que haber visto un canal o buscar algo parecido.
  static const int _subscribedScore = 4;
  static const int _searchScore = 2;
  static const int _maxWatchedScore = 3;

  final Set<String> subscribedChannels;

  /// Cuántos videos de cada canal se han visto.
  final Map<String, int> watchedPerChannel;

  /// Las búsquedas recientes, tal como se escribieron.
  final List<String> searches;

  /// Ids de los videos ya vistos.
  final Set<String> seen;

  RelatedRanker({
    this.subscribedChannels = const {},
    this.watchedPerChannel = const {},
    this.searches = const [],
    this.seen = const {},
  }) : _searchWords = [for (final query in searches) QueryChannelMatcher.words(query)].where((w) => w.isNotEmpty).toList();

  final List<List<String>> _searchWords;

  List<VideoSummary> rank(List<VideoSummary> videos) {
    final scored = [for (var i = 0; i < videos.length; i++) (video: videos[i], index: i, score: _score(videos[i]))];
    scored.sort((a, b) {
      final bySeen = (seen.contains(a.video.id) ? 1 : 0) - (seen.contains(b.video.id) ? 1 : 0);
      if (bySeen != 0) return bySeen;
      final byScore = b.score - a.score;
      return byScore != 0 ? byScore : a.index - b.index;
    });
    return [for (final entry in scored) entry.video];
  }

  int _score(VideoSummary video) {
    var score = 0;
    final channelId = video.channelId;
    if (channelId != null) {
      if (subscribedChannels.contains(channelId)) score += _subscribedScore;
      final watched = watchedPerChannel[channelId] ?? 0;
      score += watched > _maxWatchedScore ? _maxWatchedScore : watched;
    }
    if (_matchesASearch(video)) score += _searchScore;
    return score;
  }

  /// Una búsqueda casa si todas sus palabras están en el título o en el nombre del canal.
  bool _matchesASearch(VideoSummary video) {
    if (_searchWords.isEmpty) return false;
    final words = QueryChannelMatcher.words('${video.title} ${video.channel}').toSet();
    return _searchWords.any((query) => query.every(words.contains));
  }
}
