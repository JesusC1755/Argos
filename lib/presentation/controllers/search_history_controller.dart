import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Últimas búsquedas, guardadas solo en el teléfono. La más reciente va primero.
class SearchHistoryController extends ChangeNotifier {
  static const String _key = 'search_history';
  static const int maxEntries = 20;

  List<String> _entries = const [];

  List<String> get entries => _entries;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _entries = prefs.getStringList(_key) ?? const [];
    notifyListeners();
  }

  /// Añade [query] al principio; si ya estaba (sin distinguir mayúsculas) se mueve.
  Future<void> add(String query) async {
    final text = query.trim();
    if (text.isEmpty) return;
    await _save([text, ..._entries.where((e) => e.toLowerCase() != text.toLowerCase())].take(maxEntries).toList());
  }

  Future<void> remove(String query) => _save(_entries.where((e) => e != query).toList());

  Future<void> clear() => _save(const []);

  Future<void> _save(List<String> entries) async {
    _entries = entries;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, entries);
  }
}
