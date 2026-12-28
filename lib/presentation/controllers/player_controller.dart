import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/models/media_info.dart';
import '../../domain/models/player_state.dart';
import '../../domain/models/stream_option.dart';
import '../../domain/ports/player_engine_port.dart';

/// Reproduce el video analizado y permite cambiar de calidad sin perder la posición.
class PlayerController extends ChangeNotifier {
  final IPlayerEngine _engine;
  late final StreamSubscription<PlayerState> _subscription;

  PlayerController({required IPlayerEngine engine}) : _engine = engine {
    _subscription = _engine.states.listen((state) {
      _state = state;
      notifyListeners();
    });
  }

  PlayerState _state = const PlayerState();
  MediaInfo? _info;
  StreamOption? _quality;

  PlayerState get state => _state;

  /// Calidad que se está reproduciendo; null si no se ha empezado.
  StreamOption? get quality => _quality;

  bool get hasVideo => _info != null;
  bool get canSeek => hasVideo && _state.duration > Duration.zero && _state.error == null;

  /// Reproduce [info] con la calidad [quality] (un video, no un audio). Si ya se está
  /// reproduciendo ese mismo video, solo cambia de calidad y sigue desde la posición actual; si no,
  /// empieza en [start].
  Future<void> play(MediaInfo info, StreamOption quality, {Duration start = Duration.zero}) async {
    assert(!quality.isAudioOnly, 'El reproductor necesita una calidad de video');
    final sameVideo = _info?.url == info.url;
    if (sameVideo && quality == _quality) return;
    _info = info;
    await _load(quality, sameVideo ? _state.position : start);
  }

  Future<void> togglePlayPause() => _state.isPlaying ? _engine.pause() : _engine.play();

  Future<void> seekTo(Duration position) => _engine.seekTo(position);

  /// Desplaza la reproducción sin salirse del intervalo del video.
  Future<void> seekBy(Duration offset) {
    if (!canSeek) return Future.value();
    final position = (_state.position + offset).inMilliseconds.clamp(0, _state.duration.inMilliseconds);
    return seekTo(Duration(milliseconds: position));
  }

  /// Mantiene la pantalla encendida mientras el video se ve en grande.
  Future<void> setKeepScreenOn(bool keep) => _engine.setKeepScreenOn(keep);

  Future<void> _load(StreamOption quality, Duration start) async {
    _quality = quality;
    notifyListeners();
    final info = _info!;
    await _engine.load(
      info.url,
      height: quality.height,
      start: start,
      title: info.title,
      artist: info.uploader,
      thumbnailUrl: info.thumbnailUrl,
    );
  }

  /// Detiene la reproducción y olvida el video.
  Future<void> stop() async {
    _info = null;
    _quality = null;
    _state = const PlayerState();
    notifyListeners();
    await _engine.stop();
  }

  /// Al cerrarse el controlador se detiene la reproducción.
  @override
  void dispose() {
    _engine.stop();
    _subscription.cancel();
    super.dispose();
  }
}
