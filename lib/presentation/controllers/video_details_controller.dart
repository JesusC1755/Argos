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
  Future<VideoDetails?>? _loading;
  bool _checkedCache = false;
  bool _manualRequest = false;
  bool _requested = false;

  /// Para descartar la respuesta de un video que ya se cambió por otro.
  int _generation = 0;

  /// Datos del video que suena; null mientras llegan, si falla o si no hay video.
  VideoDetails? get details => _details;
  String? get videoId => _videoId;
  bool get isLoading => _loading != null;

  void _onNowPlayingChanged() {
    final id = _nowPlaying.video?.id;
    if (id != _videoId) {
      _videoId = id;
      _details = null;
      _loading = null;
      _checkedCache = false;
      _manualRequest = false;
      _requested = false;
      _generation++;
      notifyListeners();
    }
    if (id == null || _details != null || _loading != null || _nowPlaying.isPreparing) return;
    if (_checkedCache && (_requested || _nowPlaying.verificationPending)) return;
    _load(id);
  }

  /// Obtiene también de YouTube si el usuario pidió abrir los comentarios y no hay datos locales.
  Future<VideoDetails?> loadDetails() {
    final id = _videoId;
    if (id == null || _details != null) return Future.value(_details);
    _manualRequest = true;
    return _load(id);
  }

  Future<VideoDetails?> _load(String id) {
    final pending = _loading;
    if (pending != null) return pending;

    final generation = _generation;
    final request = _readDetails(id, generation).whenComplete(() {
      if (generation == _generation) {
        _loading = null;
        _manualRequest = false;
        notifyListeners();
      }
    });
    _loading = request;
    notifyListeners();
    return request;
  }

  Future<VideoDetails?> _readDetails(String id, int generation) async {
    try {
      var details = _cache[id];
      if (details == null && !_checkedCache) {
        try {
          details = await _engine.cachedDetails(id);
        } catch (e, st) {
          talker.warning('No se pudieron leer los datos guardados del video', e, st);
        }
        if (generation != _generation) return null;
        _checkedCache = true;
      }
      if (details == null) {
        if (!_manualRequest && (_requested || _nowPlaying.verificationPending || _nowPlaying.isPreparing)) return null;
        _requested = true;
        details = await _engine.details(id);
        if (generation != _generation) return null;
      }
      _cache[id] = details;
      if (_cache.length > _cacheSize) _cache.remove(_cache.keys.first);
      _details = details;
      return details;
    } catch (e, st) {
      talker.error('No se pudieron pedir los datos del video', e, st);
      return null;
    }
  }

  @override
  void dispose() {
    _generation++;
    _nowPlaying.removeListener(_onNowPlayingChanged);
    super.dispose();
  }
}
