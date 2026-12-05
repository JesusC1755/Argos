import '../../domain/models/search_page.dart';
import '../../domain/ports/search_engine_port.dart';
import 'paged_videos_controller.dart';

/// Resultados de una búsqueda con paginación.
class SearchResultsController extends PagedVideosController {
  final ISearchEngine _engine;

  SearchResultsController({required ISearchEngine engine}) : _engine = engine;

  String _query = '';

  String get query => _query;

  Future<void> search(String query) {
    final text = query.trim();
    if (text.isEmpty) return Future.value();
    _query = text;
    return loadFirst(() => _engine.search(text), failure: 'No se pudo buscar');
  }

  @override
  Future<SearchPage> fetchMore(String token) => _engine.more(token);
}
