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
  bool _isAnalyzing = false;
  bool _verificationRequired = false;
  String? _error;

  MediaInfo? get info => _info;
  bool get isAnalyzing => _isAnalyzing;

  /// Último error al analizar el enlace, en texto para mostrar.
  String? get error => _error;
  bool get verificationRequired => _verificationRequired;

  /// Para descartar el resultado de un análisis que ya se reemplazó por otro.
  int _analysisGeneration = 0;

  bool get isDownloading =>
      _progress?.status == DownloadStatus.downloading || _progress?.status == DownloadStatus.processing;

  /// Deja disponibles las calidades del video que quedó a cargo del reproductor.
  void setMediaInfo(MediaInfo? info) {
    if (identical(_info, info)) return;
    _info = info;
    notifyListeners();
  }

  /// Pide las calidades sin reemplazar los datos del video que sigue sonando.
  Future<MediaInfo?> analyze(String url) async {
    final validation = YouTubeUrl.validate(url);
    final generation = ++_analysisGeneration;
    _isAnalyzing = validation.isValid;
    _verificationRequired = false;
    _error = validation.errorMessage;
    notifyListeners();
    if (!validation.isValid) return null;

    try {
      final info = await _engine.analyzeUrl(validation.cleanUrl!);
      return generation == _analysisGeneration ? info : null;
    } catch (e) {
      if (generation == _analysisGeneration) {
        _verificationRequired = e is YouTubeVerificationRequired;
        _error = e is YouTubeVerificationRequired ? e.toString() : 'Error al analizar el enlace: $e';
      }
      return null;
    } finally {
      if (generation == _analysisGeneration) {
        _isAnalyzing = false;
        notifyListeners();
      }
    }
  }

  /// Descarga el video o el audio analizado con la calidad [option].
  Future<void> start(StreamOption option) async {
    final info = _info;
    if (info == null || !folders.isLoaded || isDownloading) return;
    final destination = folders.of(option.type);
    if (destination == null) return;

    _listen(_engine.download(url: info.url, option: option, destination: destination, title: info.title));
  }

  /// Si la descarga siguió en segundo plano (o terminó con la app cerrada), vuelve a mostrarla.
  Future<void> restoreActiveDownload() async {
    final stream = await _engine.attachToActiveDownload();
    if (stream == null) return;
    talker.info('Recuperando la descarga en segundo plano');
    _listen(stream);
  }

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
