import 'package:flutter/foundation.dart';

import '../../core/logging/app_logger.dart';
import '../../domain/models/comment.dart';
import '../../domain/ports/comments_engine_port.dart';
import 'player_controller.dart';
import 'video_details_controller.dart';

/// Los comentarios del video que suena, de 20 en 20. Empieza de nuevo cada vez que cambian los
/// datos del video (de ahí sale el token de la primera página). La primera página se pide cuando el
/// video ya suena, para poder enseñar el primer comentario en la tarjeta sin competir con las
/// peticiones que hacen falta para empezar a verlo; si se abre la lista antes, se pide entonces.
class CommentsController extends ChangeNotifier {
  final ICommentsEngine _engine;
  final VideoDetailsController _details;
  final PlayerController _player;

  CommentsController(
      {required ICommentsEngine engine, required VideoDetailsController details, required PlayerController player})
      : _engine = engine,
        _details = details,
        _player = player {
    _details.addListener(_onDetailsChanged);
    _player.addListener(_onPlayerChanged);
  }

  /// Token de la primera página que aún no se ha pedido.
  String? _pendingToken;

  Object? _source;
  List<Comment> _comments = const [];
  String? _nextToken;
  String? _pageCount;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _loaded = false;
  String? _error;

  /// Para descartar la respuesta de una carga que ya se reemplazó por otra.
  int _generation = 0;

  List<Comment> get comments => _comments;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasMore => _nextToken != null;

  /// Último error en texto para mostrar; si ya hay [comments] es el de "cargar más".
  String? get error => _error;

  /// El video tiene comentarios (o aún no se sabe): lo que decide si se enseña su tarjeta. Es falso
  /// si el video los desactivó o si ya se pidieron y no hay ninguno.
  bool get isVisible => _details.details?.commentsToken != null && !(_loaded && _comments.isEmpty && _error == null);

  /// Cuántos comentarios tiene: el número corto de la página del video («2,4 M») o, si falta, el total de YouTube.
  String? get countText => _details.details?.commentsCountText ?? _pageCount;

  void _onDetailsChanged() {
    final details = _details.details;
    if (identical(details, _source)) return;
    _source = details;
    final token = details?.commentsToken;
    _generation++;
    _comments = const [];
    _nextToken = null;
    _pageCount = null;
    _error = null;
    _loaded = false;
    _isLoadingMore = false;
    _isLoading = token != null;
    _pendingToken = token;
    notifyListeners();
    _onPlayerChanged();
  }

  void _onPlayerChanged() {
    if (_pendingToken != null && _player.state.isPlaying) ensureLoaded();
  }

  /// Pide la primera página si aún no se ha pedido (se llama al abrir la lista de comentarios).
  Future<void> ensureLoaded() async {
    final token = _pendingToken;
    if (token == null) return;
    _pendingToken = null;
    await _loadFirst(token, _generation);
  }

  Future<void> _loadFirst(String token, int generation) async {
    try {
      final page = await _engine.page(token);
      if (generation != _generation) return;
      _comments = page.comments;
      _nextToken = page.nextToken;
      _pageCount = page.countText;
      _loaded = true;
    } catch (e, st) {
      if (generation != _generation) return;
      talker.error('No se pudieron cargar los comentarios', e, st);
      _error = 'No se pudieron cargar los comentarios: $e';
    }
    _isLoading = false;
    notifyListeners();
  }

  /// Vuelve a pedir la primera página después de un error.
  Future<void> retry() async {
    final token = _details.details?.commentsToken;
    if (token == null || _isLoading || _loaded) return;
    final generation = ++_generation;
    _error = null;
    _isLoading = true;
    notifyListeners();
    await _loadFirst(token, generation);
  }

  Future<void> loadMore() async {
    final token = _nextToken;
    if (token == null || _isLoading || _isLoadingMore) return;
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
    _details.removeListener(_onDetailsChanged);
    _player.removeListener(_onPlayerChanged);
    super.dispose();
  }
}
