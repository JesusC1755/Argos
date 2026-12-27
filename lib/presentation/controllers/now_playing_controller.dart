import 'package:flutter/foundation.dart';

import '../../domain/models/video_summary.dart';
import 'download_controller.dart';
import 'playback_progress_recorder.dart';
import 'player_controller.dart';
import 'watch_history_controller.dart';

/// El video que está sonando en toda la app. Sigue reproduciéndose al salir de su pantalla (lo
/// muestra el mini-reproductor) y al pasar la app a segundo plano.
class NowPlayingController extends ChangeNotifier {
  static const int _historySize = 50;

  final PlayerController player;
  final DownloadController downloads;
  final WatchHistoryController _history;

  NowPlayingController({required this.player, required this.downloads, required WatchHistoryController history})
      : _history = history {
    player.addListener(_onPlayerChanged);
  }

  VideoSummary? _video;
  VideoSummary? _requestedVideo;
  bool _returningToPrevious = false;
  PlaybackProgressRecorder? _recorder;

  /// Para descartar el arranque de un video que ya se reemplazó por otro.
  int _generation = 0;

  bool _isPreparing = false;
  bool _verificationPending = false;
  bool _expanded = false;

  /// Los videos que se vieron antes del actual en esta sesión, el último al final.
  final List<VideoSummary> _previous = [];

  /// El video cargado; null si no hay ninguno.
  VideoSummary? get video => _video;
  VideoSummary? get requestedVideo => _requestedVideo;

  /// El video actual está obteniendo sus pistas o arrancando el reproductor.
  bool get isPreparing => _isPreparing;

  /// La última consulta nueva pidió verificación. Un resultado de caché no confirma recuperación.
  bool get verificationPending => _verificationPending;

  void _onPlayerChanged() {
    if (!player.state.verificationRequired || _verificationPending) return;
    _verificationPending = true;
    notifyListeners();
  }

  /// El video se ve en grande (pantalla completa); si no, queda en la tarjeta flotante.
  bool get isExpanded => _expanded;

  /// Hay un video visto antes del actual al que volver.
  bool get canGoPrevious => _previous.isNotEmpty;

  /// El video es el actual o ya se vio en esta sesión.
  bool hasSeen(String id) => _video?.id == id || _previous.any((v) => v.id == id);

  /// Pasa el video a pantalla completa o a la tarjeta. Sin video cargado no hay nada que ampliar.
  /// En grande la pantalla no se apaga sola.
  void setExpanded(bool expanded) {
    expanded = expanded && _video != null;
    if (expanded == _expanded) return;
    _expanded = expanded;
    notifyListeners();
    player.setKeepScreenOn(expanded);
  }

  /// Muestra [video]. Si ya es el que suena no hace nada, así que volver a su pantalla no lo reinicia.
  /// El que sonaba queda en la lista de vistos, para poder volver con [openPrevious].
  Future<void> open(VideoSummary video) {
    if (player.hasVideo && _video?.id == video.id) return Future.value();
    if (_isPreparing && _requestedVideo?.id == video.id) return Future.value();
    return _start(video);
  }

  /// Vuelve al video visto justo antes. Sin nada que recuperar no hace nada.
  Future<void> openPrevious() async {
    final previous = _previous.lastOrNull;
    if (previous == null || (_isPreparing && _requestedVideo?.id == previous.id)) return;
    await _start(previous, returningToPrevious: true);
  }

  /// Vuelve a intentar con el video actual (tras un error al analizarlo).
  Future<void> retry() {
    final target = _requestedVideo ?? _video;
    if (target == null || _isPreparing) return Future.value();
    return _start(target, returningToPrevious: _returningToPrevious);
  }

  /// Detiene el video y lo quita de la tarjeta flotante.
  Future<void> close() async {
    _generation++;
    _releaseRecorder();
    _video = null;
    _requestedVideo = null;
    _returningToPrevious = false;
    _isPreparing = false;
    _previous.clear();
    downloads.setMediaInfo(null);
    setExpanded(false);
    notifyListeners();
    await player.stop();
  }

  /// Analiza el video y lo reproduce en la mejor calidad, desde donde se dejó si ya se había visto.
  Future<void> _start(VideoSummary video, {bool returningToPrevious = false}) async {
    final generation = ++_generation;
    _requestedVideo = video;
    _returningToPrevious = returningToPrevious;
    if (!player.hasVideo) _video = video;
    _isPreparing = true;
    notifyListeners();
    try {
      final info = await downloads.analyze(video.url);
      if (generation != _generation) return;
      if (downloads.verificationRequired) _verificationPending = true;
      if (info == null) return;
      if (info.videoOptions.isEmpty) {
        if (!player.hasVideo) downloads.setMediaInfo(info);
        return;
      }

      final previous = player.hasVideo ? _video : null;
      _releaseRecorder();
      if (previous != null) await player.stop();
      if (generation != _generation) return;

      if (returningToPrevious) {
        _previous.removeLast();
      } else if (previous != null && previous.id != video.id) {
        _previous.add(previous);
        if (_previous.length > _historySize) _previous.removeAt(0);
      }
      _video = video;
      _requestedVideo = null;
      _returningToPrevious = false;
      downloads.setMediaInfo(info);
      notifyListeners();
      await player.play(info, info.videoOptions.first, start: _history.resumeAt(video.id) ?? Duration.zero);
      if (generation != _generation) return;
      if (!info.fromCache && !player.state.verificationRequired) _verificationPending = false;
      _history.record(video);
      _recorder = PlaybackProgressRecorder(player: player, history: _history, video: video);
    } finally {
      if (generation == _generation) {
        _isPreparing = false;
        notifyListeners();
      }
    }
    await downloads.restoreActiveDownload();
  }

  void _releaseRecorder() {
    _recorder?.dispose();
    _recorder = null;
  }

  @override
  void dispose() {
    _generation++;
    player.removeListener(_onPlayerChanged);
    _releaseRecorder();
    super.dispose();
  }
}
