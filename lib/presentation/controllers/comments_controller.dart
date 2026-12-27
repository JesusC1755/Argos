import 'package:flutter/foundation.dart';

import '../../core/logging/app_logger.dart';
import '../../domain/models/comment.dart';
import '../../domain/ports/comments_engine_port.dart';
import 'player_controller.dart';
import 'video_details_controller.dart';

/// Restaura la primera página guardada por video. Cuando falta, la pide al empezar a reproducir
/// o cuando el usuario abre la lista. Durante la verificación solo ese gesto permite consultar.
class CommentsController extends ChangeNotifier {
  final ICommentsEngine _engine;
  final VideoDetailsController _details;
  final PlayerController _player;
  final bool Function()? _automaticRequestsPaused;

  CommentsController({
    required ICommentsEngine engine,
    required VideoDetailsController details,
    required PlayerController player,
    bool Function()? automaticRequestsPaused,
  })
      : _engine = engine,
        _details = details,
        _player = player,
        _automaticRequestsPaused = automaticRequestsPaused {
    _details.addListener(_onDetailsChanged);
    _player.addListener(_onPlayerChanged);
  }

  String? _videoId;
  Future<void>? _readingCache;
  Future<void>? _firstPageRequest;
  bool _manualRequest = false;
  List<Comment> _comments = const [];
  String? _nextToken;
  String? _pageCount;
  bool _isLoadingMore = false;
  bool _loaded = false;
  String? _error;

  /// Para descartar la respuesta de una carga que ya se reemplazó por otra.
  int _generation = 0;

  List<Comment> get comments => _comments;
  bool get automaticRequestsPaused => _automaticRequestsPaused?.call() == true;
  bool get isLoading => _firstPageRequest != null ||
      (!_loaded && _error == null && _details.details?.commentsToken != null && !automaticRequestsPaused);
  bool get isLoadingMore => _isLoadingMore;
  bool get hasMore => _nextToken != null;

  /// Último error en texto para mostrar; si ya hay [comments] es el de "cargar más".
  String? get error => _error;

  bool get _disabled => _details.details != null && _details.details?.commentsToken == null;

  /// La tarjeta puede mostrar comentarios guardados aunque todavía falten los datos del video.
  bool get isVisible => !_disabled && (_comments.isNotEmpty || (_details.details?.commentsToken != null && !_loaded));

  /// Permite una carga manual aunque aún falte el token de la primera página.
  bool get canRequest => _videoId != null && !_disabled && !_loaded;

  /// Cuántos comentarios tiene: el número corto de la página del video («2,4 M») o, si falta, el total de YouTube.
  String? get countText => _details.details?.commentsCountText ?? _pageCount;

  void _onDetailsChanged() {
    final id = _details.videoId;
    if (id != _videoId) {
      _videoId = id;
      final generation = ++_generation;
      _firstPageRequest = null;
      _manualRequest = false;
      _comments = const [];
      _nextToken = null;
      _pageCount = null;
      _error = null;
      _loaded = false;
      _isLoadingMore = false;
      _readingCache = id == null ? null : _restoreCached(id, generation);
    }
    notifyListeners();
    _onPlayerChanged();
  }

  void _onPlayerChanged() {
    if (_details.details?.commentsToken != null && _error == null && _player.state.isPlaying && !automaticRequestsPaused) {
      _ensureFirst();
    }
  }

  Future<void> _restoreCached(String videoId, int generation) async {
    try {
      final page = await _engine.cachedFirstPage(videoId);
      if (generation != _generation || page == null || _loaded) return;
      _applyFirstPage(page);
      notifyListeners();
    } catch (e, st) {
      talker.warning('No se pudieron leer los comentarios guardados', e, st);
    }
  }

  /// Pide la primera página si aún no se ha pedido (se llama al abrir la lista de comentarios).
  Future<void> ensureLoaded() {
    if (!canRequest) return Future.value();
    _manualRequest = true;
    return _ensureFirst();
  }

  Future<void> _ensureFirst() {
    final id = _videoId;
    if (id == null || !canRequest) return Future.value();
    final pending = _firstPageRequest;
    if (pending != null) return pending;
    final generation = _generation;
    _error = null;
    final request = _loadFirst(id, generation).whenComplete(() {
      if (generation != _generation) return;
      _firstPageRequest = null;
      _manualRequest = false;
      notifyListeners();
    });
    _firstPageRequest = request;
    notifyListeners();
    return request;
  }

  Future<void> _loadFirst(String videoId, int generation) async {
    try {
      await _readingCache;
      if (generation != _generation || _loaded || (!_manualRequest && automaticRequestsPaused)) return;
      var details = _details.details;
      if (details == null && _manualRequest) details = await _details.loadDetails();
      if (generation != _generation) return;
      if (details == null) {
        _error = 'No se pudieron cargar los comentarios.';
        return;
      }
      final token = details.commentsToken;
      if (token == null) return;
      final page = await _engine.firstPage(videoId, token);
      if (generation == _generation) _applyFirstPage(page);
    } catch (e, st) {
      if (generation != _generation) return;
      talker.error('No se pudieron cargar los comentarios', e, st);
      _error = 'No se pudieron cargar los comentarios: $e';
    }
  }

  void _applyFirstPage(CommentsPage page) {
    _comments = page.comments;
    _nextToken = page.nextToken;
    _pageCount = page.countText;
    _loaded = true;
  }

  /// Vuelve a pedir la primera página después de un error.
  Future<void> retry() => ensureLoaded();

  Future<void> loadMore() async {
    final token = _nextToken;
    if (token == null || isLoading || _isLoadingMore || automaticRequestsPaused) return;
    final generation = _generation;
    _isLoadingMore = true;
    _error = null;
    notifyListeners();

    try {
      final page = await _engine.page(token);
      if (generation != _generation) return;
      final known = _comments.map((c) => c.id).toSet();
      _comments = [..._comments, ...page.comments.where((c) => known.add(c.id))];
      _nextToken = page.nextToken;
    } catch (e, st) {
      if (generation != _generation) return;
      talker.error('Error al cargar más comentarios', e, st);
      _error = 'No se pudieron cargar más comentarios: $e';
    }
    _isLoadingMore = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _generation++;
    _details.removeListener(_onDetailsChanged);
    _player.removeListener(_onPlayerChanged);
    super.dispose();
  }
}
