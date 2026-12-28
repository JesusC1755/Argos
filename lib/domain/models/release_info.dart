import '../../core/utils/app_version.dart';

/// Una versión publicada de Argos en GitHub.
class ReleaseInfo {
  final AppVersion version;
  final String tag;

  /// Notas de la versión, en texto tal como las escribió quien publicó el release.
  final String notes;
  final ReleaseApk? apk;

  const ReleaseInfo({required this.version, required this.tag, required this.notes, this.apk});
}

/// APK publicado para una arquitectura compatible con el dispositivo.
class ReleaseApk {
  final String name;
  final String? sha256;
  final bool hasChecksums;

  const ReleaseApk({required this.name, this.sha256, this.hasChecksums = false});
}
