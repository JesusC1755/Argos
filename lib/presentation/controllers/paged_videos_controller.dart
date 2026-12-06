import 'package:flutter/foundation.dart';

import '../../core/logging/app_logger.dart';
import '../../domain/models/search_page.dart';
import '../../domain/models/video_summary.dart';

/// Lista de videos que se carga por páginas ("cargar más" al llegar al final): la base de los
/// resultados de búsqueda y de los videos de un canal.
abstract class PagedVideosController extends ChangeNotifier {
  List<VideoSummary> _items = const [];
  String? _nextToken;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  String? _error;

  /// Para descartar la respuesta de una carga que ya se reemplazó por otra.
  int _generation = 0;

  List<VideoSummary> get items => _items;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasMore => _nextToken != null;

  /// Último error en texto para mostrar; si ya hay [items] es el de "cargar más".
  String? get error => _error;

  /// Pide la página que sigue a la del [token].
  @protected
  Future<SearchPage> fetchMore(String token);

  /// Se llama con la primera página cuando llega, antes de avisar a quien escucha; las clases que
  /// guardan algo más que los videos (el canal destacado de una búsqueda) lo recogen aquí. No se
  /// llama si la respuesta ya quedó obsoleta por otra carga.
  @protected
  void onFirstPage(SearchPage page) {}

  /// Ordena los videos de cada página que llega antes de añadirlos a la lista. Por defecto los
  /// deja como vienen.
  @protected
  List<VideoSummary> arrange(List<VideoSummary> page) => page;

  /// Empieza de cero: vacía la lista y carga la primera página con [request]. [failure] encabeza
  /// el mensaje si falla.
  @protected
  Future<void> loadFirst(Future<SearchPage> Function() request, {required String failure}) async {
    final generation = ++_generation;
    _items = const [];
    _nextToken = null;
    _error = null;
    _isLoading = true;
    _isLoadingMore = false;
    notifyListeners();

    try {
      final page = await request();
      if (generation != _generation) return;
      _items = arrange(page.items);
      _nextToken = page.nextToken;
      onFirstPage(page);
    } catch (e, st) {
      if (generation != _generation) return;
      talker.error(failure, e, st);
      _error = '$failure: $e';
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
      final page = await fetchMore(token);
      if (generation != _generation) return;
      final known = _items.map((v) => v.id).toSet();
      _items = [..._items, ...arrange(page.items.where((v) => known.add(v.id)).toList())];
      _nextToken = page.nextToken;
    } catch (e, st) {
      if (generation != _generation) return;
      talker.error('Error al cargar más videos', e, st);
      _error = 'No se pudieron cargar más videos: $e';
    }
    _isLoadingMore = false;
    notifyListeners();
  }
}
