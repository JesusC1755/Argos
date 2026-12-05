import 'package:flutter/foundation.dart';

import '../../core/logging/app_logger.dart';
import '../../domain/models/video_summary.dart';
import '../../domain/ports/search_engine_port.dart';

/// Resultados de una búsqueda con paginación ("cargar más" al llegar al final de la lista).
class SearchResultsController extends ChangeNotifier {
  final ISearchEngine _engine;

  SearchResultsController({required ISearchEngine engine}) : _engine = engine;

  String _query = '';
  List<VideoSummary> _items = const [];
  String? _nextToken;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  String? _error;

  /// Para descartar la respuesta de una búsqueda que ya se reemplazó por otra.
  int _generation = 0;

  String get query => _query;
  List<VideoSummary> get items => _items;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasMore => _nextToken != null;

  /// Último error en texto para mostrar; si ya hay [items] es el de "cargar más".
  String? get error => _error;

  Future<void> search(String query) async {
    final text = query.trim();
    if (text.isEmpty) return;
    final generation = ++_generation;
    _query = text;
    _items = const [];
    _nextToken = null;
    _error = null;
    _isLoading = true;
    _isLoadingMore = false;
    notifyListeners();

    try {
      final page = await _engine.search(text);
      if (generation != _generation) return;
      _items = page.items;
      _nextToken = page.nextToken;
    } catch (e, st) {
      if (generation != _generation) return;
      talker.error('Error al buscar "$text"', e, st);
      _error = 'No se pudo buscar: $e';
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<void> loadMore() async {
    final token = _nextToken;
    if (token == null || _isLoading || _isLoadingMore) return;
    final generation = _generation;
    _isLoadingMore = true;
    _error = null;
    notifyListeners();

    try {
      final page = await _engine.more(token);
      if (generation != _generation) return;
      final known = _items.map((v) => v.id).toSet();
      _items = [..._items, ...page.items.where((v) => known.add(v.id))];
      _nextToken = page.nextToken;
    } catch (e, st) {
      if (generation != _generation) return;
      talker.error('Error al cargar más resultados', e, st);
      _error = 'No se pudieron cargar más resultados: $e';
    }
    _isLoadingMore = false;
    notifyListeners();
  }
}
