import '../../core/utils/app_version.dart';
import '../../domain/models/release_info.dart';

/// Interpreta los releases de Argos y elige el APK según el orden de arquitecturas de Android.
class ReleaseParser {
  static final _tag = RegExp(r'^v?\d+\.\d+\.\d+$');
  static final _apk = RegExp(r'^Argos-(\d+\.\d+\.\d+)-Android-(arm64|arm64-v8a|armeabi-v7a|x86|x86_64|universal)\.apk$');
  static final _digest = RegExp(r'^sha256:([0-9a-fA-F]{64})$');
  static final _checksumLine = RegExp(r'^([0-9a-fA-F]{64})[ \t]+\*?(.+?)\s*$');

  static ReleaseInfo? parse(Map<String, dynamic> json, List<String> supportedAbis) {
    final tag = json['tag_name'];
    if (tag is! String || !_tag.hasMatch(tag) || json['draft'] != false || json['prerelease'] != false) return null;
    final version = AppVersion.parse(tag);
    if (version == null) return null;

    final assets = json['assets'];
    final uploaded = assets is List
        ? assets.whereType<Map<String, dynamic>>().where((asset) => asset['state'] == 'uploaded')
        : const <Map<String, dynamic>>[];
    final hasChecksums = uploaded.any((asset) => asset['name'] == 'SHA256SUMS.txt');
    final apks = <String, ReleaseApk>{};
    for (final asset in uploaded) {
      final name = asset['name'];
      if (name is! String) continue;
      final match = _apk.firstMatch(name);
      if (match == null || match[1] != version.toString()) continue;
      final abi = match[2] == 'arm64' ? 'arm64-v8a' : match[2]!;
      final digest = asset['digest'];
      apks[abi] = ReleaseApk(
        name: name,
        sha256: digest is String ? (_digest.firstMatch(digest)?[1]?.toLowerCase()) : null,
        hasChecksums: hasChecksums,
      );
    }
    final apk = [...supportedAbis, 'universal'].map((abi) => apks[abi]).whereType<ReleaseApk>().firstOrNull;
    final body = json['body'];
    return ReleaseInfo(version: version, tag: tag, notes: body is String ? body.trim() : '', apk: apk);
  }

  /// La suma SHA-256 de [fileName] en un `SHA256SUMS.txt` (líneas `<hash>  <archivo>`).
  static String? sha256For(String sums, String fileName) {
    for (final line in sums.split('\n')) {
      final match = _checksumLine.firstMatch(line.trim());
      if (match != null && match[2] == fileName) return match[1]!.toLowerCase();
    }
    return null;
  }
}
