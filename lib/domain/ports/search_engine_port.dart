import '../models/search_page.dart';

abstract class ISearchEngine {
  /// Primera página de resultados de [query].
  Future<SearchPage> search(String query);

  /// Página siguiente, con el [token] de la anterior.
  Future<SearchPage> more(String token);
}
