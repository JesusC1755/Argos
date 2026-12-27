import '../models/download_destination.dart';
import '../models/download_progress.dart';
import '../models/media_info.dart';
import '../models/stream_option.dart';

/// YouTube pidió verificar el acceso al reproductor para esta consulta.
class YouTubeVerificationRequired implements Exception {
  const YouTubeVerificationRequired();

  @override
  String toString() => 'YouTube pidió verificar esta reproducción.';
}

abstract class IMediaEngine {
  /// Analiza el enlace de YouTube y devuelve las calidades disponibles, sin descargar.
  Future<MediaInfo> analyzeUrl(String url);

  /// Ejecuta la descarga y emite eventos reactivos de progreso.
  Stream<DownloadProgress> download({
    required String url,
    required StreamOption option,
    required DownloadDestination destination,
    required String title,
  });

  /// Si hay una descarga en curso (o un resultado que la UI no recibió, p. ej. porque la app
  /// estaba cerrada), devuelve su progreso para volver a mostrarlo. Null si no hay ninguna.
  Future<Stream<DownloadProgress>?> attachToActiveDownload();
}
