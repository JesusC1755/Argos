import 'dart:collection';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../core/logging/app_logger.dart';
import '../../core/utils/topic_classifier.dart';
import '../../domain/models/video_summary.dart';
import '../../domain/models/video_topic.dart';
import '../../domain/ports/home_feed_store_port.dart';
import '../../domain/ports/search_engine_port.dart';
import '../../domain/ports/video_details_engine_port.dart';
import 'feed_controller.dart';
import 'search_history_controller.dart';
import 'subscriptions_controller.dart';
import 'watch_history_controller.dart';

enum HomeFilterKind { all, subscriptions, resume, topic }

/// Un filtro del Inicio: uno de los fijos, o un tema ([topic]) que sale de lo que se ve y se busca.
class HomeFilter {
  final HomeFilterKind kind;
  final VideoTopic? topic;

  const HomeFilter._(this.kind) : topic = null;

  const HomeFilter.topic(VideoTopic this.topic) : kind = HomeFilterKind.topic;

  static const all = HomeFilter._(HomeFilterKind.all);
  static const subscriptions = HomeFilter._(HomeFilterKind.subscriptions);
  static const resume = HomeFilter._(HomeFilterKind.resume);

  @override
  bool operator ==(Object other) => other is HomeFilter && other.kind == kind && other.topic == topic;

  @override
  int get hashCode => Object.hash(kind, topic);
}

/// El Inicio. YouTube no da un inicio propio sin cuenta, así que se arma aquí con lo que se sabe
/// de quien mira: las novedades de sus suscripciones, videos parecidos a los últimos que vio y
/// resultados de sus últimas búsquedas, intercalados sin repetir y sin lo ya visto. Sin nada de
/// eso (instalación nueva) se llena con búsquedas de arranque.
///
/// Los filtros por tema (Música, Videojuegos…) se deducen de lo visto y buscado: un tema aparece
/// cuando hay suficientes videos o búsquedas suyas, y se llena con lo que se ve de ese tema.
///
/// Recupera la última lista guardada. Las fuentes se consultan al deslizar para actualizar o al
/// mostrar Inicio después de [_staleAfter] desde la última actualización.
class HomeFeedController extends ChangeNotifier {
  static const Duration _staleAfter = Duration(minutes: 30);
  static const int _parallelRequests = 3;

  /// De cuántos videos vistos se piden los relacionados, y cuántos se toman de cada uno.
  static const int _watchedSources = 5;
  static const int _perWatched = 6;

  /// Cuántas búsquedas recientes alimentan el Inicio y cuántos videos se toman de cada una.
  static const int _searchSources = 3;
  static const int _perSearch = 10;

  /// Cuántos videos del historial se miran para deducir los temas, cuántos videos o búsquedas
  /// hacen falta para ofrecer un tema y cuántos temas se ofrecen como mucho.
  static const int _topicHistory = 30;
  static const int _minTopicWeight = 2;
  static const int _maxTopics = 4;

  /// Cuántas búsquedas se piden para llenar un tema: canales que se ven de ese tema y una búsqueda reciente.
  static const int _topicChannels = 2;

  /// Búsquedas con las que se llena el Inicio cuando no hay suscripciones, historial ni búsquedas.
  static const List<String> seedQueries = ['música popular', 'noticias de hoy', 'tecnología'];

  final ISearchEngine _search;
  final IVideoDetailsEngine _details;
  final FeedController _feed;
  final SubscriptionsController _subscriptions;
  final WatchHistoryController _history;
  final SearchHistoryController _searches;
  final DateTime Function() _now;
  final bool Function()? _automaticRequestsPaused;
  final IHomeFeedStore? _store;

  HomeFeedController({
    required ISearchEngine search,
    required IVideoDetailsEngine details,
    required FeedController feed,
    required SubscriptionsController subscriptions,
    required WatchHistoryController history,
    required SearchHistoryController searches,
    bool Function()? automaticRequestsPaused,
    IHomeFeedStore? store,
    DateTime Function() now = DateTime.now,
  })  : _search = search,
        _details = details,
        _feed = feed,
        _subscriptions = subscriptions,
        _history = history,
        _searches = searches,
        _automaticRequestsPaused = automaticRequestsPaused,
        _store = store,
        _restoring = store != null,
        _now = now;

  /// Relacionados de cada video visto, resultados de cada búsqueda y lo pedido para cada tema.
  final Map<String, List<VideoSummary>> _relatedOf = {};
  final Map<String, List<VideoSummary>> _bySearch = {};
  final Map<VideoTopic, List<VideoSummary>> _byTopic = {};
  final Set<VideoTopic> _loadingTopics = {};

  /// Los temas de cada video ya clasificado, para no repetir el trabajo en cada pintado.
  final Map<String, Set<VideoTopic>> _topicsOfVideo = {};

  HomeFilter _filter = HomeFilter.all;
  DateTime? _loadedAt;
  late final Future<void> _cacheReady = _restore();
  bool _restoring;

  /// Lista que se conserva al reabrir, durante una actualización o si la siguiente consulta falla.
  List<VideoSummary>? _retainedItems;
  bool _refreshing = false;
  String? _error;

  /// Para descartar las respuestas de una actualización que ya se reemplazó por otra.
  int _generation = 0;

  /// El filtro elegido; vuelve a Todos si ya no existe (ya no hay videos a medias o el tema dejó de ofrecerse).
  HomeFilter get filter => filters.contains(_filter) ? _filter : HomeFilter.all;

  /// Los filtros que se ofrecen: Todos siempre; Suscripciones y Seguir viendo si hay qué enseñar;
  /// y los temas que más se ven.
  List<HomeFilter> get filters => [
        HomeFilter.all,
        if (_subscriptions.channels.isNotEmpty) HomeFilter.subscriptions,
        if (_resumable.isNotEmpty) HomeFilter.resume,
        for (final topic in _topics) HomeFilter.topic(topic),
      ];

  /// Lo que se ve con el filtro elegido.
  List<VideoSummary> get items {
    final filter = this.filter;
    return switch (filter.kind) {
      HomeFilterKind.all => _allItems,
      HomeFilterKind.subscriptions => _feed.items,
      HomeFilterKind.resume => _resumable,
      HomeFilterKind.topic => _topicItems(filter.topic!),
    };
  }

  /// Hay algo cargándose que cambiaría lo que se ve con el filtro elegido.
  bool get isLoading {
    final filter = this.filter;
    return switch (filter.kind) {
      HomeFilterKind.all => _restoring || _refreshing || _feed.isLoading,
      HomeFilterKind.subscriptions => _feed.isLoading,
      HomeFilterKind.resume => false,
      HomeFilterKind.topic => _loadingTopics.contains(filter.topic),
    };
  }

  /// Aviso para cuando no hay nada que enseñar porque falló la carga; null si no falló.
  String? get error => _error;

  Future<void> loadCached() => _cacheReady;

  Future<void> _restore() async {
    final store = _store;
    if (store == null) return;
    final generation = _generation;
    try {
      final snapshot = await store.read();
      if (generation != _generation || snapshot == null) return;
      _retainedItems = snapshot.items;
      _loadedAt = snapshot.refreshedAt;
    } catch (e, st) {
      talker.warning('No se pudo recuperar la lista de Inicio guardada', e, st);
    } finally {
      if (generation == _generation) {
        _restoring = false;
        notifyListeners();
      }
    }
  }

  List<String> get _recentSearches => _searches.entries;

  List<VideoSummary> get _resumable => [
        for (final entry in _history.entries)
          if (entry.resumeAt != null) entry.video,
      ];

  bool get _hasNoSignals => _subscriptions.channels.isEmpty && _history.entries.isEmpty && _recentSearches.isEmpty;

  /// Las búsquedas que alimentan el Inicio: las recientes o, sin ninguna señal, las de arranque.
  List<String> get _mixQueries => _hasNoSignals ? seedQueries : _recentSearches.take(_searchSources).toList();

  Set<String> get _seen => {for (final entry in _history.entries) entry.video.id};

  // --- Mezcla de Todos ---

  List<VideoSummary> get _allItems {
    final retained = _retainedItems;
    return retained == null ? _mix() : _unseen(retained);
  }

  /// Las suscripciones, los parecidos a lo visto y las búsquedas, uno de cada a su turno, sin lo ya visto.
  List<VideoSummary> _mix() {
    final similar = _interleave([
      for (final entry in _history.entries.take(_watchedSources)) _relatedOf[entry.video.id] ?? const [],
    ]);
    // Las búsquedas de arranque solo están en memoria mientras no había nada más; si siguen ahí, sirven.
    final searched = _interleave([for (final query in [..._mixQueries, ...seedQueries]) _bySearch[query] ?? const []]);
    return _unseen(_interleave([_feed.items, similar, searched]));
  }

  /// [videos] sin los ya vistos ni repetidos.
  List<VideoSummary> _unseen(Iterable<VideoSummary> videos) {
    final seen = _seen;
    final known = <String>{};
    return [
      for (final video in videos)
        if (!seen.contains(video.id) && known.add(video.id)) video,
    ];
  }

  /// Un video de cada lista a su turno: el primero de cada una, luego el segundo…
  static List<VideoSummary> _interleave(List<List<VideoSummary>> lists) {
    final longest = lists.fold(0, (longest, list) => max(longest, list.length));
    return [
      for (var i = 0; i < longest; i++)
        for (final list in lists)
          if (i < list.length) list[i],
    ];
  }

  // --- Temas ---

  Set<VideoTopic> _topicsOf(VideoSummary video) => _topicsOfVideo.putIfAbsent(video.id, () => TopicClassifier.of(video));

  /// El tema que domina en [videos] (al menos 4 de cada 10); null si ninguno.
  VideoTopic? _dominantTopic(List<VideoSummary> videos) {
    final counts = <VideoTopic, int>{};
    for (final video in videos) {
      for (final topic in _topicsOf(video)) {
        counts[topic] = (counts[topic] ?? 0) + 1;
      }
    }
    final best = counts.entries.fold<MapEntry<VideoTopic, int>?>(null, (best, e) {
      if (best == null || e.value > best.value || (e.value == best.value && e.key.index < best.key.index)) return e;
      return best;
    });
    return best != null && best.value >= videos.length * 0.4 ? best.key : null;
  }

  /// Los temas que se ofrecen, del que más se ve al que menos. Pesa cada video visto de ese tema y
  /// cada búsqueda reciente cuyos resultados son de ese tema.
  List<VideoTopic> get _topics {
    final weights = <VideoTopic, int>{};
    for (final entry in _history.entries.take(_topicHistory)) {
      for (final topic in _topicsOf(entry.video)) {
        weights[topic] = (weights[topic] ?? 0) + 1;
      }
    }
    for (final query in _recentSearches.take(_searchSources)) {
      final topic = _dominantTopic(_bySearch[query] ?? const []);
      if (topic != null) weights[topic] = (weights[topic] ?? 0) + 1;
    }
    final ranked = weights.entries.where((e) => e.value >= _minTopicWeight).toList()
      ..sort((a, b) => b.value != a.value ? b.value - a.value : a.key.index - b.key.index);
    return [for (final entry in ranked.take(_maxTopics)) entry.key];
  }

  /// Lo pedido para el tema, y detrás lo que ya está cargado en otras fuentes y es de ese tema.
  List<VideoSummary> _topicItems(VideoTopic topic) {
    final loaded = [
      ..._feed.items,
      for (final list in _relatedOf.values) ...list,
      for (final list in _bySearch.values) ...list,
      ...?_retainedItems,
    ];
    return _unseen([
      ...?_byTopic[topic],
      for (final video in loaded)
        if (_topicsOf(video).contains(topic)) video,
    ]);
  }

  /// Qué buscar para llenar [topic]: los canales de ese tema que más se ven, una búsqueda reciente
  /// de ese tema y, si no hay nada, la búsqueda de siempre del tema.
  List<String> _topicQueries(VideoTopic topic) {
    final perChannel = <String, int>{};
    for (final entry in _history.entries.take(_topicHistory)) {
      if (!_topicsOf(entry.video).contains(topic)) continue;
      final name = _plainChannelName(entry.video.channel);
      if (name.isNotEmpty) perChannel[name] = (perChannel[name] ?? 0) + 1;
    }
    // Un canal visto más veces va antes; con las mismas, el visto más recientemente.
    final channels = perChannel.keys.toList();
    final byWeight = [...channels]..sort((a, b) => perChannel[b]! != perChannel[a]! ? perChannel[b]! - perChannel[a]! : channels.indexOf(a) - channels.indexOf(b));

    final searched = _recentSearches.take(_searchSources).where((q) => _dominantTopic(_bySearch[q] ?? const []) == topic);
    final queries = <String>[];
    for (final query in [...byWeight.take(_topicChannels), ...searched.take(1)]) {
      if (!queries.any((q) => q.toLowerCase() == query.toLowerCase())) queries.add(query);
    }
    return queries.isEmpty ? [topic.seedQuery] : queries;
  }

  /// El nombre del canal sin lo que añade YouTube a los de música: «Juanes - Topic» y «JuanesVEVO» son Juanes.
  static String _plainChannelName(String channel) =>
      channel.replaceAll(RegExp(r'\s*-\s*Topic$', caseSensitive: false), '').replaceAll(RegExp(r'\s*vevo$', caseSensitive: false), '').trim();

  // --- Acciones ---

  Future<void> select(HomeFilter filter) async {
    _filter = filter;
    _error = null;
    notifyListeners();
    if (filter == HomeFilter.subscriptions) {
      await _feed.start();
      return;
    }
    final topic = filter.topic;
    if (topic == null || _byTopic.containsKey(topic) || _loadingTopics.contains(topic)) return;
    final generation = _generation;
    try {
      await _loadTopic(topic, generation);
    } catch (e, st) {
      talker.error('No se pudo cargar el tema ${topic.label} del Inicio', e, st);
      if (generation == _generation) {
        _error = 'No se pudieron cargar los videos de ${topic.label}.';
        notifyListeners();
      }
    }
  }

  /// Vuelve a pedirlo todo (deslizar para actualizar).
  Future<void> refresh() async {
    if (_restoring) await loadCached();
    await _refreshHome(automatic: false);
  }

  bool get _automaticPaused => _automaticRequestsPaused?.call() ?? false;

  /// Carga al mostrar Inicio por primera vez o renueva el contenido después de media hora.
  Future<void> refreshIfStale() async {
    if (_restoring) await loadCached();
    final loadedAt = _loadedAt;
    if (_refreshing || _automaticPaused) return;
    if (loadedAt != null && _now().difference(loadedAt) < _staleAfter) {
      if (_retainedItems == null) await _feed.start();
      return;
    }
    await _refreshHome(automatic: true);
  }

  Future<void> _refreshHome({required bool automatic}) async {
    final generation = ++_generation;
    final visible = _allItems;
    if (visible.isNotEmpty) _retainedItems = visible;
    _refreshing = true;
    _error = null;
    notifyListeners();

    final firstLoad = _loadedAt == null && _feed.failedChannels == 0;
    final subscriptions = automatic && firstLoad ? _feed.start() : _feed.refresh(automatic: automatic);
    final queries = _mixQueries.toSet();
    final tasks = <Future<void> Function()>[
      for (final entry in _history.entries.take(_watchedSources)) () => _loadRelated(entry.video.id, generation),
      for (final query in queries) () => _loadSearch(query, generation),
    ];
    final failures = await _runLimited(tasks, automatic: automatic);
    await subscriptions;

    if (generation != _generation) return;
    // Con los temas y las búsquedas ya en memoria se sabe qué tema está abierto, y se renueva.
    final topic = filter.topic;
    var topicFailed = false;
    if (topic != null && (!automatic || !_automaticPaused)) {
      try {
        await _loadTopic(topic, generation, automatic: automatic);
      } catch (e, st) {
        topicFailed = true;
        talker.error('No se pudo cargar el tema ${topic.label} del Inicio', e, st);
      }
      if (generation != _generation) return;
    }
    _refreshing = false;
    if (automatic && _automaticPaused) {
      notifyListeners();
      return;
    }
    final failed = failures == tasks.length && !_feed.hasFetchedVideos &&
        (tasks.isNotEmpty || _feed.failedChannels > 0);
    HomeFeedSnapshot? snapshot;
    if (!failed) {
      _forgetUnused(queries, keepTopic: topic);
      final items = _mix();
      if (items.isNotEmpty) {
        final refreshedAt = _now();
        _loadedAt = refreshedAt;
        _retainedItems = null;
        snapshot = HomeFeedSnapshot(refreshedAt: refreshedAt, items: items);
      } else if (_retainedItems == null) {
        _loadedAt = _now();
      }
    }
    if (failed && _allItems.isEmpty) {
      _error = 'No se pudieron cargar videos. Desliza hacia abajo para reintentar.';
    } else if (topicFailed) {
      _error = 'No se pudieron cargar los videos de ${topic!.label}.';
    }
    notifyListeners();
    if (snapshot != null) {
      try {
        await _store?.replace(snapshot);
      } catch (e, st) {
        talker.warning('No se pudo guardar la lista de Inicio', e, st);
      }
    }
  }

  Future<void> _loadRelated(String videoId, int generation) async {
    final related = (await _details.details(videoId)).related.take(_perWatched).toList();
    if (generation != _generation) return;
    _relatedOf[videoId] = related;
    notifyListeners();
  }

  Future<void> _loadSearch(String query, int generation) async {
    final items = (await _search.search(query)).items.take(_perSearch).toList();
    if (generation != _generation) return;
    _bySearch[query] = items;
    notifyListeners();
  }

  /// Pide lo que llena [topic] (hasta tres búsquedas) y lo deja intercalado. Falla si fallan todas.
  Future<void> _loadTopic(VideoTopic topic, int generation, {bool automatic = false}) async {
    _loadingTopics.add(topic);
    notifyListeners();
    try {
      final queries = _topicQueries(topic);
      final results = List<List<VideoSummary>>.filled(queries.length, const []);
      final failures = await _runLimited([
        for (var i = 0; i < queries.length; i++)
          () async => results[i] = (await _search.search(queries[i])).items.take(_perSearch).toList(),
      ], automatic: automatic);
      if (automatic && _automaticPaused) return;
      if (failures == queries.length) throw StateError('Fallaron las búsquedas del tema');
      if (generation == _generation) _byTopic[topic] = _interleave(results);
    } finally {
      _loadingTopics.remove(topic);
      notifyListeners();
    }
  }

  /// Se tiran los resultados que ya no se usan, para que no crezcan ni se enseñen viejos.
  void _forgetUnused(Set<String> queries, {required VideoTopic? keepTopic}) {
    final watched = {for (final entry in _history.entries.take(_watchedSources)) entry.video.id};
    _relatedOf.removeWhere((id, _) => !watched.contains(id));
    _bySearch.removeWhere((query, _) => !queries.contains(query));
    _byTopic.removeWhere((topic, _) => topic != keepTopic);
  }

  /// Corre las tareas con [_parallelRequests] a la vez; una que falla no detiene a las demás.
  /// Devuelve cuántas fallaron.
  Future<int> _runLimited(List<Future<void> Function()> tasks, {required bool automatic}) async {
    final queue = Queue.of(tasks);
    var failures = 0;

    Future<void> worker() async {
      while (queue.isNotEmpty && (!automatic || !_automaticPaused)) {
        try {
          await queue.removeFirst()();
        } catch (e, st) {
          failures++;
          talker.error('Falló una fuente del Inicio', e, st);
        }
      }
    }

    await Future.wait(List.generate(min(_parallelRequests, tasks.length), (_) => worker()));
    return failures;
  }

  @override
  void dispose() {
    _generation++;
    super.dispose();
  }
}
