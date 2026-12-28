import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';

import '../domain/models/release_info.dart';
import '../domain/ports/app_updater_port.dart';
import 'github/release_parser.dart';

/// Actualizaciones de la app: las peticiones y la instalación las hace el lado nativo
/// (`update/`) y aquí se interpreta el release.
class NativeAppUpdater implements IAppUpdater {
  static const MethodChannel _channel = MethodChannel('io.github.jesusc1755.argos/updater');
  static const EventChannel _progressChannel = EventChannel('io.github.jesusc1755.argos/update_progress');
  static const _pageSize = 100;

  @override
  Future<String> installedVersion() async => await _invoke<String>('installedVersion') ?? '';

  @override
  Future<ReleaseInfo?> latestRelease() async {
    final abis = (await _invoke<List<Object?>>('supportedAbis') ?? []).whereType<String>().toList();
    ReleaseInfo? latest;
    for (var page = 1;; page++) {
      final json = await _invoke<String>('releasePage', {'page': page, 'size': _pageSize});
      final releases = jsonDecode(json ?? '[]') as List<dynamic>;
      for (final release in releases.whereType<Map<String, dynamic>>()) {
        final candidate = ReleaseParser.parse(release, abis);
        if (candidate != null && (latest == null || candidate.version > latest.version)) latest = candidate;
      }
      if (releases.length < _pageSize) return latest;
    }
  }

  @override
  Future<InstallResult> install(ReleaseInfo release, {required void Function(double progress) onProgress}) async {
    final apk = release.apk;
    if (apk == null) throw const UpdateException('Esta versión no tiene un APK compatible.');

    final hash = apk.sha256 ?? await _publishedChecksum(release.tag, apk);
    if (hash == null) throw const UpdateException('La versión publicada no incluye una suma SHA-256 para este APK.');

    final subscription = _progressChannel.receiveBroadcastStream().listen((percent) {
      if (percent is num) onProgress((percent / 100).clamp(0.0, 1.0));
    });
    try {
      final result = await _invoke<String>('installUpdate', {
        'tag': release.tag,
        'version': release.version.toString(),
        'apkName': apk.name,
        'sha256': hash,
      });
      return switch (result) {
        'needsPermission' => InstallResult.needsPermission,
        'started' => InstallResult.started,
        _ => throw const UpdateException('Android no pudo abrir el instalador.'),
      };
    } finally {
      await subscription.cancel();
    }
  }

  Future<String?> _publishedChecksum(String tag, ReleaseApk apk) async {
    if (!apk.hasChecksums) return null;
    final sums = await _invoke<String>('fetchChecksums', {'tag': tag});
    return ReleaseParser.sha256For(sums ?? '', apk.name);
  }

  /// Llama al lado nativo y convierte sus errores en [UpdateException] con el mensaje limpio.
  Future<T?> _invoke<T>(String method, [Object? arguments]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on PlatformException catch (e) {
      throw UpdateException(e.message ?? 'Error desconocido');
    }
  }
}
