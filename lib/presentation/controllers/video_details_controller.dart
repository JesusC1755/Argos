import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../../core/logging/app_logger.dart';
import '../../domain/models/video_details.dart';
import '../../domain/ports/video_details_engine_port.dart';
import 'now_playing_controller.dart';

/// Canal, descripción y relacionados del video actual. Espera a que termine la preparación del
/// reproductor y reutiliza los datos recientes al volver a un video.
class VideoDetailsController extends ChangeNotifier {
  static const int _cacheSize = 20;

  final IVideoDetailsEngine _engine;
  final NowPlayingController _nowPlaying;

  VideoDetailsController({required IVideoDetailsEngine engine, required NowPlayingController nowPlaying})
      : _engine = engine,
        _nowPlaying = nowPlaying {
    _nowPlaying.addListener(_onNowPlayingChanged);
  }

  final LinkedHashMap<String, VideoDetails> _cache = LinkedHashMap();
  String? _videoId;
  VideoDetails? _details;
  bool _requested = false;

  /// Para descartar la respuesta de un video que ya se cambió por otro.
  int _generation = 0;

  /// Datos del video que suena; null mientras llegan, si falla o si no hay video.
  VideoDetails? get details => _details;

  void _onNowPlayingChanged() {
    final id = _nowPlaying.video?.id;
    if (id != _videoId) {
      _videoId = id;
      _details = null;
      _requested = false;
      _generation++;
      notifyListeners();
    }
    if (id == null || _requested || _nowPlaying.isPreparing) return;
    _requested = true;
    final cached = _cache[id];
    if (cached == null) {
      _fetch(id, _generation);
    } else {
      _details = cached;
      notifyListeners();
    }
  }

  Future<void> _fetch(String id, int generation) async {
    try {
      final details = await _engine.details(id);
      _cache[id] = details;
      if (_cache.length > _cacheSize) _cache.remove(_cache.keys.first);
      if (generation != _generation) return;
      _details = details;
      notifyListeners();
    } catch (e, st) {
      talker.error('No se pudieron pedir los datos del video', e, st);
    }
  }

  @override
  void dispose() {
    _generation++;
    _nowPlaying.removeListener(_onNowPlayingChanged);
    super.dispose();
  }
}
