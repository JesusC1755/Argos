import 'package:flutter/foundation.dart';

import '../../domain/models/video_summary.dart';
import 'download_controller.dart';
import 'playback_progress_recorder.dart';
import 'player_controller.dart';
import 'watch_history_controller.dart';

/// El video que está sonando en toda la app. Sigue reproduciéndose al salir de su pantalla (lo
/// muestra el mini-reproductor) y al pasar la app a segundo plano.
class NowPlayingController extends ChangeNotifier {
  final PlayerController player;
  final DownloadController downloads;
  final WatchHistoryController _history;

  NowPlayingController({required this.player, required this.downloads, required WatchHistoryController history})
      : _history = history;

  VideoSummary? _video;
  PlaybackProgressRecorder? _recorder;

  /// Para descartar el arranque de un video que ya se reemplazó por otro.
  int _generation = 0;

  bool _watchScreenOpen = false;

  /// El video cargado; null si no hay ninguno.
  VideoSummary? get video => _video;

  /// La pantalla del video está abierta. Solo una vista recibe el video a la vez, así que mientras
  /// lo está el mini-reproductor no lo dibuja.
  bool get isWatchScreenOpen => _watchScreenOpen;

  void setWatchScreenOpen(bool open) {
    if (open == _watchScreenOpen) return;
    _watchScreenOpen = open;
    notifyListeners();
  }

  /// Muestra [video]. Si ya es el que suena no hace nada, así que volver a su pantalla no lo reinicia.
  Future<void> open(VideoSummary video) async {
    if (_video?.id == video.id) return;
    await _start(video);
  }

  /// Vuelve a intentar con el video actual (tras un error al analizarlo).
  Future<void> retry() {
    final video = _video;
    return video == null ? Future.value() : _start(video);
  }

  /// Detiene el video y lo quita del mini-reproductor.
  Future<void> close() async {
    _generation++;
    _releaseRecorder();
    _video = null;
    notifyListeners();
    await player.stop();
  }

  /// Analiza el video y lo reproduce en la mejor calidad, desde donde se dejó si ya se había visto.
  Future<void> _start(VideoSummary video) async {
    final generation = ++_generation;
    _releaseRecorder();
    _video = video;
    notifyListeners();
    if (player.hasVideo) await player.stop();

    await downloads.analyze(video.url);
    final info = downloads.info;
    if (generation != _generation || info == null || info.videoOptions.isEmpty) return;

    await player.play(info, info.videoOptions.first, start: _history.resumeAt(video.id) ?? Duration.zero);
    if (generation != _generation) return;
    _history.record(video);
    _recorder = PlaybackProgressRecorder(player: player, history: _history, video: video);
    await downloads.restoreActiveDownload();
  }

  void _releaseRecorder() {
    _recorder?.dispose();
    _recorder = null;
  }

  @override
  void dispose() {
    _releaseRecorder();
    super.dispose();
  }
}
