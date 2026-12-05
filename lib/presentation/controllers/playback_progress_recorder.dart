import 'dart:async';

import '../../domain/models/video_summary.dart';
import 'player_controller.dart';
import 'watch_history_controller.dart';

/// Guarda en el historial hasta dónde se va viendo [video]: al pausar, cada 15 s mientras suena
/// y al cerrar. Así, si el sistema mata la app, se pierde poco. [dispose] debe llamarse antes que
/// el del reproductor, que al cerrarse deja de informar la posición.
class PlaybackProgressRecorder {
  static const Duration interval = Duration(seconds: 15);

  final PlayerController _player;
  final WatchHistoryController _history;
  final VideoSummary _video;
  late final Timer _timer;
  bool _wasPlaying = false;

  PlaybackProgressRecorder({required PlayerController player, required WatchHistoryController history, required VideoSummary video})
      : _player = player,
        _history = history,
        _video = video {
    _player.addListener(_onPlayerChanged);
    _timer = Timer.periodic(interval, (_) {
      if (_player.state.isPlaying) _save();
    });
  }

  void _onPlayerChanged() {
    final playing = _player.state.isPlaying;
    if (_wasPlaying && !playing) _save();
    _wasPlaying = playing;
  }

  void _save() {
    final position = _player.state.position;
    if (position > Duration.zero) _history.savePosition(_video, position);
  }

  void dispose() {
    _timer.cancel();
    _player.removeListener(_onPlayerChanged);
    final position = _player.state.position;
    // Al cerrar la pantalla el árbol de widgets está bloqueado y el historial avisa a las listas
    // que lo muestran: se guarda en el siguiente microtask.
    if (position > Duration.zero) scheduleMicrotask(() => _history.savePosition(_video, position));
  }
}
