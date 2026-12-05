import '../../core/utils/app_version.dart';
import '../../domain/models/release_info.dart';

/// Convierte el JSON de `GitHubReleases.kt` en un [ReleaseInfo]. De los archivos del release
/// usa el APK `*-Android-arm64.apk` y las sumas `SHA256SUMS.txt`.
class ReleaseParser {
  static const String apkSuffix = '-Android-arm64.apk';
  static const String sumsName = 'SHA256SUMS.txt';

  /// El release, o null si no tiene una versión legible o no trae el APK.
  static ReleaseInfo? parse(Map<String, dynamic> json) {
    final version = AppVersion.parse(json['tag_name'] as String?);
    final assets = (json['assets'] as List?)?.whereType<Map>().toList() ?? const [];
    final apk = assets.where((a) => (a['name'] as String? ?? '').endsWith(apkSuffix)).firstOrNull;
    final apkUrl = apk?['browser_download_url'];
    if (version == null || apk == null || apkUrl is! String) return null;

    final sums = assets.where((a) => a['name'] == sumsName).firstOrNull;
    return ReleaseInfo(
      version: version,
      name: (json['name'] as String?)?.trim().isNotEmpty == true ? json['name'] as String : 'Argos $version',
      notes: (json['body'] as String?)?.trim() ?? '',
      apkName: apk['name'] as String,
      apkUrl: apkUrl,
      apkSize: (apk['size'] as num?)?.toInt(),
      sumsUrl: sums?['browser_download_url'] as String?,
    );
  }

  /// La suma SHA-256 de [fileName] en un `SHA256SUMS.txt` (líneas `<hash>  <archivo>`).
  static String? sha256For(String sums, String fileName) {
    for (final line in sums.split('\n')) {
      final match = RegExp(r'^([0-9a-fA-F]{64})\s+\*?(.+?)\s*$').firstMatch(line.trim());
      if (match != null && match[2] == fileName) return match[1]!.toLowerCase();
    }
    return null;
  }
}
