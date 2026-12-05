import '../models/watch_entry.dart';

/// Videos vistos y el punto donde se dejaron, guardados solo en el teléfono.
abstract class IWatchHistoryStore {
  /// Todas las entradas, la más reciente primero.
  Future<List<WatchEntry>> all();

  /// Guarda [entry]; si ya había una del mismo video, la reemplaza.
  Future<void> upsert(WatchEntry entry);

  Future<void> remove(String videoId);

  Future<void> clear();
}
