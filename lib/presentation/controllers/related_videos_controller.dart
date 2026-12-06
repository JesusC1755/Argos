import '../../core/utils/related_ranker.dart';
import '../../domain/models/search_page.dart';
import '../../domain/models/video_details.dart';
import '../../domain/models/video_summary.dart';
import '../../domain/ports/video_details_engine_port.dart';
import 'paged_videos_controller.dart';
import 'search_history_controller.dart';
import 'subscriptions_controller.dart';
import 'video_details_controller.dart';
import 'watch_history_controller.dart';

/// Con qué se filtran los videos relacionados.
enum RelatedFilter { all, subscribed, sameChannel }

/// Los videos que se recomiendan bajo el que suena: los que trae YouTube con el video y los de las
/// páginas siguientes, cada página reordenada con lo que se sabe de quien mira (suscripciones,
/// historial y búsquedas). Empieza de nuevo cada vez que cambian los datos del video.
class RelatedVideosController extends PagedVideosController {
  /// Con un filtro puesto se piden páginas hasta tener al menos [_minVisible] videos, sin pasar de [_maxFillPages].
  static const int _minVisible = 5;
  static const int _maxFillPages = 4;

  final IVideoDetailsEngine _engine;
  final VideoDetailsController _details;
  final SubscriptionsController _subscriptions;
  final WatchHistoryController _history;
  final SearchHistoryController _searches;

  RelatedVideosController({
    required IVideoDetailsEngine engine,
    required VideoDetailsController details,
    required SubscriptionsController subscriptions,
    required WatchHistoryController history,
    required SearchHistoryController searches,
  })  : _engine = engine,
        _details = details,
        _subscriptions = subscriptions,
        _history = history,
        _searches = searches {
    _details.addListener(_onDetailsChanged);
  }

  VideoDetails? _source;
  RelatedFilter _filter = RelatedFilter.all;

  /// El filtro elegido; vuelve a [RelatedFilter.all] si ya no hay videos que lo cumplan.
  RelatedFilter get filter => availableFilters.contains(_filter) ? _filter : RelatedFilter.all;

  /// Los filtros con algún video; [RelatedFilter.all] siempre.
  List<RelatedFilter> get availableFilters => [
        RelatedFilter.all,
        for (final filter in [RelatedFilter.subscribed, RelatedFilter.sameChannel])
          if (items.any((v) => _matches(filter, v))) filter,
      ];

  /// Los videos que cumplen el filtro elegido, en el orden de la lista.
  List<VideoSummary> get visibleItems {
    final filter = this.filter;
    return filter == RelatedFilter.all ? items : items.where((v) => _matches(filter, v)).toList();
  }

  /// El canal del video que suena; null mientras llegan sus datos.
  String? get channelName => _source?.channel.name;

  bool _matches(RelatedFilter filter, VideoSummary video) => switch (filter) {
        RelatedFilter.all => true,
        RelatedFilter.subscribed => video.channelId != null && _subscriptions.isSubscribed(video.channelId!),
        RelatedFilter.sameChannel => video.channelId != null && video.channelId == _source?.channel.id,
      };

  /// Elige el filtro. Si deja pocos videos a la vista pide más páginas para llenarlo.
  Future<void> select(RelatedFilter filter) async {
    _filter = filter;
    notifyListeners();
    for (var page = 0; page < _maxFillPages; page++) {
      if (this.filter != filter || filter == RelatedFilter.all || visibleItems.length >= _minVisible) return;
      if (!hasMore || isLoadingMore || error != null) return;
      await loadMore();
    }
  }

  void _onDetailsChanged() {
    final details = _details.details;
    if (identical(details, _source)) return;
    _source = details;
    _filter = RelatedFilter.all;
    loadFirst(
      () async => SearchPage(items: details?.related ?? const [], nextToken: details?.relatedToken),
      failure: 'No se pudieron cargar los videos relacionados',
    );
  }

  @override
  Future<SearchPage> fetchMore(String token) => _engine.moreRelated(token);

  @override
  List<VideoSummary> arrange(List<VideoSummary> page) {
    final watched = <String, int>{};
    for (final entry in _history.entries) {
      final id = entry.video.channelId;
      if (id != null) watched[id] = (watched[id] ?? 0) + 1;
    }
    return RelatedRanker(
      subscribedChannels: {for (final channel in _subscriptions.channels) channel.id},
      watchedPerChannel: watched,
      searches: _searches.entries,
      seen: {for (final entry in _history.entries) entry.video.id},
    ).rank(page);
  }

  @override
  void dispose() {
    _details.removeListener(_onDetailsChanged);
    super.dispose();
  }
}
