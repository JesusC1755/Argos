import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/logging/app_logger.dart';
import '../../core/utils/app_version.dart';
import '../../domain/models/release_info.dart';
import '../../domain/ports/app_updater_port.dart';

enum UpdateStatus { idle, checking, upToDate, available, downloading, needsPermission, installing, error }

/// Busca versiones nuevas de Argos en GitHub, las descarga y abre el instalador.
class UpdateController extends ChangeNotifier {
  static const String _lastCheckKey = 'update_last_check';
  static const String _dismissedKey = 'update_dismissed';
  static const Duration checkInterval = Duration(hours: 24);

  final IAppUpdater _updater;
  final DateTime Function() _now;

  UpdateController({required IAppUpdater updater, DateTime Function() now = DateTime.now})
      : _updater = updater,
        _now = now;

  UpdateStatus _status = UpdateStatus.idle;
  String? _installedVersion;
  ReleaseInfo? _release;
  String? _dismissedVersion;
  double _progress = 0;
  String? _error;

  UpdateStatus get status => _status;

  /// Versión instalada, p. ej. `0.1.0`; null hasta que se lee.
  String? get installedVersion => _installedVersion;

  /// La versión nueva disponible; null si no hay o ya se tiene la última.
  ReleaseInfo? get release => _release;

  /// Avance de la descarga, de 0 a 1.
  double get progress => _progress;

  /// Último error en texto para mostrar.
  String? get error => _error;

  bool get isBusy => _status == UpdateStatus.checking || _status == UpdateStatus.downloading;

  /// La barra de aviso se muestra con una versión nueva que el usuario no ha descartado.
  bool get showBanner =>
      _release != null &&
      _dismissedVersion != _release!.version.toString() &&
      const {
        UpdateStatus.available,
        UpdateStatus.downloading,
        UpdateStatus.needsPermission,
        UpdateStatus.installing,
        UpdateStatus.error,
      }.contains(_status);

  /// Al abrir la app: consulta en silencio, como mucho una vez cada 24 h si ya se estaba al día.
  /// Mientras haya una versión nueva sin instalar vuelve a consultar en cada apertura.
  Future<void> checkOnStartup() async {
    final prefs = await SharedPreferences.getInstance();
    _dismissedVersion = prefs.getString(_dismissedKey);
    _installedVersion ??= await _updater.installedVersion();
    notifyListeners();

    final last = prefs.getInt(_lastCheckKey);
    if (last != null && _now().difference(DateTime.fromMillisecondsSinceEpoch(last)) < checkInterval) return;
    await check(silent: true);
  }

  /// Consulta si hay una versión nueva. Con [silent] un fallo (sin red) solo va al log.
  Future<void> check({bool silent = false}) async {
    if (isBusy) return;
    _status = UpdateStatus.checking;
    _error = null;
    notifyListeners();

    try {
      _installedVersion ??= await _updater.installedVersion();
      final latest = await _updater.latestRelease();
      final current = AppVersion.parse(_installedVersion);
      final isNewer = latest != null && current != null && latest.version > current;
      _release = isNewer ? latest : null;
      _status = isNewer ? UpdateStatus.available : UpdateStatus.upToDate;
      if (!isNewer) {
        await (await SharedPreferences.getInstance()).setInt(_lastCheckKey, _now().millisecondsSinceEpoch);
      }
    } catch (e, st) {
      talker.error('No se pudo buscar actualizaciones', e, st);
      _status = silent ? UpdateStatus.idle : UpdateStatus.error;
      _error = silent ? null : 'No se pudo buscar actualizaciones: $e';
    }
    notifyListeners();
  }

  /// Descarga la versión nueva y abre el instalador. Si ya se descargó (faltaba el permiso o se
  /// canceló la instalación) solo vuelve a abrir el instalador.
  Future<void> update() async {
    final release = _release;
    if (release == null || isBusy) return;
    final alreadyDownloaded = _status == UpdateStatus.needsPermission || _status == UpdateStatus.installing;
    _error = null;

    try {
      if (!alreadyDownloaded) {
        _status = UpdateStatus.downloading;
        _progress = 0;
        notifyListeners();
        await _updater.download(release, onProgress: (value) {
          _progress = value;
          notifyListeners();
        });
      }
      final result = await _updater.install();
      _status = result == InstallResult.needsPermission ? UpdateStatus.needsPermission : UpdateStatus.installing;
    } catch (e, st) {
      talker.error('No se pudo actualizar', e, st);
      _status = UpdateStatus.error;
      _error = 'No se pudo actualizar: $e';
    }
    notifyListeners();
  }

  /// Oculta la barra para la versión actual; reaparece con una versión más nueva.
  Future<void> dismiss() async {
    final release = _release;
    if (release == null) return;
    _dismissedVersion = release.version.toString();
    notifyListeners();
    await (await SharedPreferences.getInstance()).setString(_dismissedKey, _dismissedVersion!);
  }
}
