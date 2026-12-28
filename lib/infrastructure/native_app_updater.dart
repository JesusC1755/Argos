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

  ReleaseInfo? _prepared;

  @override
  Future<String> installedVersion() async => await _invoke<String>('installedVersion') ?? '';

  @override
  Future<ReleaseInfo?> latestRelease() async {
    final json = await _invoke<String>('latestRelease');
    return ReleaseParser.parse(jsonDecode(json ?? '{}') as Map<String, dynamic>);
  }

  Future<void> _download(ReleaseInfo release, void Function(double) onProgress) async {
    final sha256 = await _sha256Of(release);
    final subscription = _progressChannel.receiveBroadcastStream().listen((percent) => onProgress((percent as num) / 100));
    try {
      await _invoke<void>('download', {'url': release.apkUrl, 'sha256': sha256});
    } finally {
      await subscription.cancel();
    }
  }

  @override
  Future<InstallResult> install(ReleaseInfo release, {required void Function(double progress) onProgress}) async {
    try {
      if (!identical(_prepared, release)) {
        _prepared = null;
        await _download(release, onProgress);
      }
      final result = await _invoke<String>('install');
      _prepared = release;
      return result == 'needsPermission' ? InstallResult.needsPermission : InstallResult.started;
    } catch (_) {
      _prepared = null;
      rethrow;
    }
  }

  Future<String?> _sha256Of(ReleaseInfo release) async {
    final url = release.sumsUrl;
    if (url == null) return null;
    final sums = await _invoke<String>('fetchText', {'url': url});
    return ReleaseParser.sha256For(sums ?? '', release.apkName);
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
