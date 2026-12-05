import '../models/release_info.dart';

/// Qué pasó al pedir la instalación.
enum InstallResult {
  /// Se abrió el instalador del sistema.
  started,

  /// Falta el permiso de instalar apps: se abrió su pantalla de ajustes.
  needsPermission,
}

/// Fallo del actualizador; [toString] es el texto que se muestra al usuario.
class UpdateException implements Exception {
  final String message;

  const UpdateException(this.message);

  @override
  String toString() => message;
}

abstract class IAppUpdater {
  /// Versión de la app instalada, p. ej. `0.1.0`.
  Future<String> installedVersion();

  /// Último release publicado; null si no trae un APK compatible.
  Future<ReleaseInfo?> latestRelease();

  /// Descarga el APK de [release] y comprueba su suma. [onProgress] recibe de 0 a 1.
  Future<void> download(ReleaseInfo release, {void Function(double progress)? onProgress});

  /// Abre el instalador del sistema con el APK ya descargado.
  Future<InstallResult> install();
}
