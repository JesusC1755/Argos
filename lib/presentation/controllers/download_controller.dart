import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/logging/app_logger.dart';
import '../../core/utils/youtube_url.dart';
import '../../domain/models/download_progress.dart';
import '../../domain/models/media_info.dart';
import '../../domain/models/stream_option.dart';
import '../../domain/ports/media_engine_port.dart';
import 'download_folders_controller.dart';

/// Estado de la descarga de un video: análisis, calidades y progreso. Es lo que usa el botón
/// de descarga de la pantalla de un video; la UI solo lo escucha y llama a sus métodos.
class DownloadController extends ChangeNotifier {
  final IMediaEngine _engine;
  final DownloadFoldersController folders;

  DownloadController({required IMediaEngine engine, required this.folders}) : _engine = engine;

  MediaInfo? _info;
  DownloadProgress? _progress;
  StreamSubscription<DownloadProgress>? _subscription;
  StreamOption? _lastOption;
  bool _isAnalyzing = false;
  String? _error;

  MediaInfo? get info => _info;
  DownloadProgress? get progress => _progress;
  bool get isAnalyzing => _isAnalyzing;

  /// Último error al analizar el enlace, en texto para mostrar.
  String? get error => _error;

  /// Para descartar el resultado de un análisis que ya se reemplazó por otro.
  int _analysisGeneration = 0;

  bool get isDownloading =>
      _progress?.status == DownloadStatus.downloading || _progress?.status == DownloadStatus.processing;

  /// Analiza el enlace de YouTube y deja disponibles [info] y sus calidades.
  Future<void> analyze(String url) async {
    final validation = YouTubeUrl.validate(url);
    final generation = ++_analysisGeneration;
    _isAnalyzing = true;
    _info = null;
    _progress = null;
    _error = validation.errorMessage;
    notifyListeners();
    if (!validation.isValid) {
      _isAnalyzing = false;
      notifyListeners();
      return;
    }

    try {
      final info = await _engine.analyzeUrl(validation.cleanUrl!);
      if (generation != _analysisGeneration) return;
      _info = info;
    } catch (e) {
      if (generation != _analysisGeneration) return;
      _error = 'Error al analizar el enlace: $e';
    }
    _isAnalyzing = false;
    notifyListeners();
  }

  /// Descarga el video o el audio analizado con la calidad [option].
  Future<void> start(StreamOption option) async {
    final info = _info;
    if (info == null || !folders.isLoaded || isDownloading) return;
    final destination = folders.of(option.type);
    if (destination == null) return;

    _lastOption = option;
    _listen(_engine.download(url: info.url, option: option, destination: destination, title: info.title));
  }

  /// Vuelve a intentar la última descarga (tras un error).
  Future<void> retry() async {
    final option = _lastOption;
    if (option != null) await start(option);
  }

  /// Si la descarga siguió en segundo plano (o terminó con la app cerrada), vuelve a mostrarla.
  Future<void> restoreActiveDownload() async {
    final stream = await _engine.attachToActiveDownload();
    if (stream == null) return;
    talker.info('Recuperando la descarga en segundo plano');
    _listen(stream);
  }

  void cancel() {
    _engine.cancel();
  }

  Future<bool> openFolder() => folders.open(_lastOption?.type ?? StreamType.video);

  void _listen(Stream<DownloadProgress> stream) {
    _subscription?.cancel();
    _subscription = stream.listen(
      (progress) {
        _progress = progress;
        notifyListeners();
      },
      onError: (Object err) {
        _progress = DownloadProgress(status: DownloadStatus.error, errorMessage: err.toString());
        notifyListeners();
      },
    );
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
