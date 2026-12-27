import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/models/video_summary.dart';
import '../../domain/models/watch_entry.dart';
import '../../domain/ports/watch_history_store_port.dart';

/// Historial de videos vistos con el punto donde se dejaron. Se puede pausar.
class WatchHistoryController extends ChangeNotifier {
  static const String _pausedKey = 'history_paused';
  static const int maxEntries = 500;

  final IWatchHistoryStore _store;
  final DateTime Function() _now;

  WatchHistoryController({required IWatchHistoryStore store, DateTime Function() now = DateTime.now})
      : _store = store,
        _now = now;

  List<WatchEntry> _entries = const [];
  bool _paused = false;
  bool _isLoaded = false;

  /// Entradas de la más reciente a la más antigua.
  List<WatchEntry> get entries => _entries;
  bool get paused => _paused;
  bool get isLoaded => _isLoaded;

  Future<void> load() async {
    try {
      _paused = (await SharedPreferences.getInstance()).getBool(_pausedKey) ?? false;
      _entries = await _store.all();
    } finally {
      _isLoaded = true;
      notifyListeners();
    }
  }

  /// Parte vista (0 a 1) de [videoId]; null si no está en el historial.
  double? progressOf(String videoId) => _find(videoId)?.progress;

  /// Posición desde la que seguir al reabrir [videoId]; null si no hay o ya casi se terminó.
  Duration? resumeAt(String videoId) => _find(videoId)?.resumeAt;

  /// Anota que se abrió [video], conservando la posición que ya tuviera.
  Future<void> record(VideoSummary video) => savePosition(video, _find(video.id)?.position ?? Duration.zero);

  /// Guarda hasta dónde se vio [video]; lo sube al principio del historial.
  Future<void> savePosition(VideoSummary video, Duration position) async {
    if (_paused) return;
    final entry = WatchEntry(video: video, position: position, watchedAt: _now());
    final all = [entry, ..._entries.where((e) => e.video.id != video.id)];
    _entries = all.take(maxEntries).toList();
    notifyListeners();
    await _store.upsert(entry);
    for (final dropped in all.skip(maxEntries)) {
      await _store.remove(dropped.video.id);
    }
  }

  Future<void> remove(String videoId) async {
    _entries = _entries.where((e) => e.video.id != videoId).toList();
    notifyListeners();
    await _store.remove(videoId);
  }

  Future<void> clear() async {
    _entries = const [];
    notifyListeners();
    await _store.clear();
  }

  Future<void> setPaused(bool paused) async {
    _paused = paused;
    notifyListeners();
    await (await SharedPreferences.getInstance()).setBool(_pausedKey, paused);
  }

  WatchEntry? _find(String videoId) {
    for (final entry in _entries) {
      if (entry.video.id == videoId) return entry;
    }
    return null;
  }
}
