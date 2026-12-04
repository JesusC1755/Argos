import 'package:flutter/services.dart';

import '../core/logging/app_logger.dart';
import '../domain/models/download_destination.dart';

/// Carpetas de destino en Android: la pública `Download/`, el selector del sistema (SAF, con
/// permiso persistente) y el explorador de archivos. Ver `MainActivity.kt` y `MediaExporter.kt`.
class PlatformFolders {
  static const MethodChannel _channel = MethodChannel('io.github.jesusc1755.argos/folder_picker');

  /// Carpeta pública `Download/` (path_provider devolvería una privada, invisible para la galería).
  static Future<String> downloadsPath() async {
    return await _channel.invokeMethod<String>('getDefaultDestination') ?? '/storage/emulated/0/Download';
  }

  /// Abre el selector de carpetas del sistema, empezando en [current]. Null si se cancela.
  static Future<DownloadDestination?> pick({DownloadDestination? current}) async {
    try {
      final picked = await _channel.invokeMapMethod<String, dynamic>('pickFolder', {'initialUri': current?.treeUri});
      final uri = picked?['uri'] as String?;
      if (uri == null) return null;
      return DownloadDestination(displayPath: picked?['path'] as String? ?? uri, treeUri: uri);
    } catch (e) {
      talker.warning('No se pudo seleccionar la carpeta: $e');
      return null;
    }
  }

  /// ¿Se puede seguir escribiendo en la carpeta? (permiso SAF vigente)
  static Future<bool> isAccessible(DownloadDestination d) async {
    if (d.treeUri == null) return true;
    try {
      return await _channel.invokeMethod<bool>('checkTreeAccess', {'uri': d.treeUri}) ?? false;
    } catch (e) {
      talker.warning('No se pudo verificar la carpeta ${d.displayPath}: $e');
      return false;
    }
  }

  /// Abre la carpeta en el explorador de archivos. False si no hay ninguno compatible.
  static Future<bool> open(DownloadDestination d) async {
    try {
      return await _channel.invokeMethod<bool>('openFolder', {'treeUri': d.treeUri, 'subdir': d.subdir}) ?? false;
    } catch (e) {
      talker.warning('No se pudo abrir el explorador de archivos: $e');
      return false;
    }
  }

  /// Android limita los permisos SAF persistentes: se liberan los de carpetas que ya no se usan.
  static Future<void> releaseUnused(Iterable<DownloadDestination> inUse) async {
    final keep = inUse.map((d) => d.treeUri).whereType<String>().toList();
    try {
      await _channel.invokeMethod('releaseUnusedFolders', {'keep': keep});
    } catch (e) {
      talker.warning('No se pudieron liberar permisos de carpetas: $e');
    }
  }
}
