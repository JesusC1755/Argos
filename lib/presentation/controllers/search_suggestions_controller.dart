import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/logging/app_logger.dart';
import '../../domain/ports/search_engine_port.dart';
import 'search_history_controller.dart';

/// Una opción de la lista que aparece al escribir.
class SearchSuggestion {
  final String text;

  /// Viene de las búsquedas recientes, no de YouTube.
  final bool fromHistory;

  const SearchSuggestion(this.text, {this.fromHistory = false});
}

/// Opciones mientras se escribe una búsqueda: primero las recientes que coinciden y luego las que
/// sugiere YouTube. Espera a que se deje de teclear antes de preguntar y descarta las respuestas
/// de textos que ya se cambiaron. Si el servicio falla solo quedan las recientes.
class SearchSuggestionsController extends ChangeNotifier {
  static const int maxFromHistory = 3;
  static const int maxTotal = 10;

  final ISearchEngine _engine;
  final SearchHistoryController _history;
  final Duration _delay;

  SearchSuggestionsController({
    required ISearchEngine engine,
    required SearchHistoryController history,
    Duration delay = const Duration(milliseconds: 250),
  })  : _engine = engine,
        _history = history,
        _delay = delay;

  String _query = '';
  List<String> _remote = const [];
  Timer? _timer;
  int _generation = 0;

  /// Vacía mientras no se haya escrito nada.
  List<SearchSuggestion> get suggestions {
    if (_query.isEmpty) return const [];
    final lower = _query.toLowerCase();
    final recent = _history.entries.where((e) => e.toLowerCase().contains(lower)).take(maxFromHistory).toList();
    final seen = recent.map((e) => e.toLowerCase()).toSet();
    return [
      for (final text in recent) SearchSuggestion(text, fromHistory: true),
      for (final text in _remote)
        if (seen.add(text.toLowerCase())) SearchSuggestion(text),
    ].take(maxTotal).toList();
  }

  /// Avisa de que el campo de búsqueda ahora contiene [text].
  void onTextChanged(String text) {
    final query = text.trim();
    if (query == _query) return;
    _query = query;
    final generation = ++_generation;
    _timer?.cancel();
    if (query.isEmpty) {
      _remote = const [];
    } else {
      _timer = Timer(_delay, () => _fetch(query, generation));
    }
    notifyListeners();
  }

  Future<void> _fetch(String query, int generation) async {
    List<String> found;
    try {
      found = await _engine.suggestions(query);
    } catch (e, st) {
      if (generation != _generation) return;
      talker.error('No se pudieron pedir sugerencias', e, st);
      found = const [];
    }
    if (generation != _generation) return;
    _remote = found;
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
