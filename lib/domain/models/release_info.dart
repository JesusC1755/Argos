import '../../core/utils/app_version.dart';

/// Una versión publicada de Argos en GitHub.
class ReleaseInfo {
  final AppVersion version;
  final String name;

  /// Notas de la versión, en texto tal como las escribió quien publicó el release.
  final String notes;
  final String apkName;
  final String apkUrl;

  ReleaseApk? get apk => ReleaseApk(name: apkName);
  final int? apkSize;

  /// Archivo `SHA256SUMS.txt` del release, si lo trae.
  final String? sumsUrl;

  const ReleaseInfo({
    required this.version,
    required this.name,
    required this.notes,
    required this.apkName,
    required this.apkUrl,
    this.apkSize,
    this.sumsUrl,
  });
}

class ReleaseApk {
  final String name;

  const ReleaseApk({required this.name});
}
