import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';

import '../core/logging/app_logger.dart';
import '../core/utils/text_sanitizer.dart';
import '../domain/models/download_destination.dart';
import '../domain/models/download_progress.dart';
import '../domain/models/media_info.dart';
import '../domain/models/stream_option.dart';
import '../domain/ports/media_engine_port.dart';
import 'youtube/media_info_parser.dart';
import 'device_permissions.dart';

/// Motor de descarga de YouTube: habla con el código Kotlin (`MainActivity` y `DownloadService`).
class NativeMediaEngine implements IMediaEngine {
  static const MethodChannel _channel = MethodChannel('io.github.jesusc1755.argos/engine');
  static const EventChannel _eventChannel = EventChannel('io.github.jesusc1755.argos/download_progress');

  StreamSubscription? _activeSubscription;
  @override
  Future<MediaInfo> analyzeUrl(String url) async {
    talker.info('Analizando $url');
    try {
      final stopwatch = Stopwatch()..start();
      final json = await _channel.invokeMethod<String>('analyzeUrl', {'url': url});
      talker.info('Análisis: ${stopwatch.elapsedMilliseconds} ms');
      if (json == null || json.isEmpty) {
        throw Exception('No se obtuvieron metadatos del video.');
      }
      return MediaInfoParser.parse(jsonDecode(json) as Map<String, dynamic>, url);
    } catch (e, st) {
      talker.error('Error al analizar el enlace', e, st);
      rethrow;
    }
  }

  @override
  Stream<DownloadProgress> download({
    required String url,
    required StreamOption option,
    required DownloadDestination destination,
    required String title,
  }) {
    // Cada descarga lleva un id: el lado nativo reenvía el último estado al suscribirse,
    // y así no se confunde con el resultado de una descarga anterior.
    final id = '${DateTime.now().microsecondsSinceEpoch}-${url.hashCode.toUnsigned(32)}';
    final controller = _listenTo(
      id,
      initial: const DownloadProgress(
        status: DownloadStatus.downloading,
        percentage: 0.0,
        currentStep: 'Iniciando descarga...',
      ),
    );

    // El lado nativo descarga en una carpeta privada y exporta el archivo al destino
    // (MediaStore o SAF), que resuelve también los nombres repetidos.
    final baseName = '${sanitizeFilename(title)} [${option.fileTag}]';

    Future<void> start() async {
      // Android 7–9 necesita permiso para escribir en Download/ (desde Android 10 se usa MediaStore).
      if (destination.treeUri == null) {
        if (!await DevicePermissions.request(AppPermission.storage)) {
          throw PlatformException(
            code: 'PERMISSION_DENIED',
            message: 'Se necesita permiso de almacenamiento para guardar en Descargas.',
          );
        }
      }
      // Android 13+: notificación de progreso. Si se deniega, la descarga sigue igual.
      await DevicePermissions.request(AppPermission.notifications);
      await _channel.invokeMethod('download', {
        'id': id,
        'url': url,
        'height': option.height ?? 0,
        'isAudioOnly': option.isAudioOnly,
        'audioFormat': option.extension,
        'baseName': baseName,
        'treeUri': destination.treeUri,
        'subdir': destination.subdir,
      });
    }

    start().catchError((Object err) {
      final message = err is PlatformException ? (err.message ?? err.code) : err.toString();
      if (!controller.isClosed) {
        controller.add(DownloadProgress(status: DownloadStatus.error, errorMessage: message));
        controller.close();
      }
      _activeSubscription?.cancel();
      _activeSubscription = null;
    });

    return controller.stream;
  }

  /// Si hay una descarga en curso (o un resultado que la UI no recibió, p. ej. porque la app
  /// estaba cerrada), devuelve su progreso para volver a mostrarlo. Null si no hay ninguna.
  @override
  Future<Stream<DownloadProgress>?> attachToActiveDownload() async {
    try {
      final snapshot = await _channel.invokeMapMethod<String, dynamic>('getActiveDownload');
      final id = snapshot?['id'] as String?;
      if (snapshot == null || id == null) return null;
      return _listenTo(id, initial: _toProgress(snapshot)).stream;
    } catch (e) {
      talker.warning('No se pudo recuperar la descarga en curso: $e');
      return null;
    }
  }

  StreamController<DownloadProgress> _listenTo(String id, {required DownloadProgress initial}) {
    final controller = StreamController<DownloadProgress>();

    void finish() {
      _activeSubscription?.cancel();
      _activeSubscription = null;
      if (!controller.isClosed) controller.close();
    }

    controller.add(initial);
    if (_isTerminal(initial.status)) {
      finish();
      return controller;
    }

    _activeSubscription?.cancel();
    _activeSubscription = _eventChannel.receiveBroadcastStream().listen(
      (dynamic event) {
        if (event is! Map || event['id'] != id || controller.isClosed) return;
        final progress = _toProgress(event);
        controller.add(progress);
        if (_isTerminal(progress.status)) finish();
      },
      onError: (err) {
        if (!controller.isClosed) {
          controller.add(DownloadProgress(status: DownloadStatus.error, errorMessage: err.toString()));
        }
        finish();
      },
    );
    return controller;
  }

  static bool _isTerminal(DownloadStatus s) =>
      s == DownloadStatus.completed || s == DownloadStatus.error || s == DownloadStatus.cancelled;

  static DownloadProgress _toProgress(Map<dynamic, dynamic> event) {
    final status = switch (event['status']?.toString()) {
      'completed' => DownloadStatus.completed,
      'error' => DownloadStatus.error,
      'cancelled' => DownloadStatus.cancelled,
      'processing' => DownloadStatus.processing,
      _ => DownloadStatus.downloading,
    };
    return DownloadProgress(
      status: status,
      percentage: ((event['progress'] as num?)?.toDouble() ?? 0.0).clamp(0.0, 100.0),
      speed: event['speed']?.toString(),
      eta: event['eta']?.toString(),
      currentStep: event['step']?.toString() ?? 'Descargando...',
      outputFilePath: event['filePath']?.toString(),
      outputUri: event['uri']?.toString(),
      errorMessage: status == DownloadStatus.error ? event['error']?.toString() : null,
    );
  }

  /// Cancela en el servicio nativo; el evento "cancelled" llega por el EventChannel.
  @override
  void cancel() {
    _channel.invokeMethod('cancelDownload');
  }
}
