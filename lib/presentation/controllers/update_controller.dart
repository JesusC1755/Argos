import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/logging/app_logger.dart';
import '../../core/utils/app_version.dart';
import '../../domain/models/release_info.dart';
import '../../domain/ports/app_updater_port.dart';

enum UpdateStatus { idle, checking, upToDate, available, incompatible, downloading, needsPermission, installing, error }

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
  ReleaseInfo? _latestRelease;
  ReleaseInfo? _release;
  String? _dismissedVersion;
  double? _progress;
  String? _error;

  UpdateStatus get status => _status;

  /// Versión instalada, p. ej. `0.1.0`; null hasta que se lee.
  String? get installedVersion => _installedVersion;

  /// Última publicación de GitHub, aunque la app instalada ya esté al día.
  ReleaseInfo? get latestRelease => _latestRelease;

  /// Versión posterior a la instalada, incluso si todavía no trae un APK compatible.
  ReleaseInfo? get release => _release;
  bool get hasUpdate => _release?.apk != null;
  bool get canReopenInstaller => _status == UpdateStatus.needsPermission || _status == UpdateStatus.installing;

  /// Avance de la descarga, de 0 a 1. Null mientras se prepara.
  double? get progress => _progress;

  /// Último error en texto para mostrar.
  String? get error => _error;

  bool get isBusy => _status == UpdateStatus.checking || _status == UpdateStatus.downloading;

  /// La barra de aviso se muestra con una versión nueva que el usuario no ha descartado.
  bool get showBanner =>
      hasUpdate &&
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
    final last = prefs.getInt(_lastCheckKey);
    if (last != null && _now().difference(DateTime.fromMillisecondsSinceEpoch(last)) < checkInterval) {
      try {
        _installedVersion ??= await _updater.installedVersion();
        notifyListeners();
        return;
      } catch (e, st) {
        talker.warning('No se pudo leer la versión instalada', e, st);
      }
    }
    await check(silent: true);
  }

  /// Consulta si hay una versión nueva. Con [silent] un fallo (sin red) solo va al log.
  Future<void> check({bool silent = false}) async {
    if (isBusy) return;
    _status = UpdateStatus.checking;
    _release = null;
    _progress = null;
    _error = null;
    notifyListeners();

    try {
      _installedVersion ??= await _updater.installedVersion();
      final current = AppVersion.parse(_installedVersion);
      if (current == null) {
        _installedVersion = null;
        throw const UpdateException('No se pudo leer la versión instalada.');
      }
      final latest = await _updater.latestRelease();
      _latestRelease = latest;
      _release = latest != null && latest.version > current ? latest : null;
      _status = switch (_release) {
        null => UpdateStatus.upToDate,
        ReleaseInfo(apk: null) => UpdateStatus.incompatible,
        _ => UpdateStatus.available,
      };
      if (_release == null) {
        await (await SharedPreferences.getInstance()).setInt(_lastCheckKey, _now().millisecondsSinceEpoch);
      }
    } catch (e, st) {
      talker.error('No se pudo buscar actualizaciones', e, st);
      _status = silent ? UpdateStatus.idle : UpdateStatus.error;
      _error = silent ? null : e is UpdateException ? e.message : 'No se pudo consultar GitHub. Vuelve a intentarlo.';
    }
    notifyListeners();
  }

  /// Prepara el APK y abre el instalador. El actualizador valida el archivo guardado al reintentar.
  Future<void> update() async {
    final release = _release;
    if (release == null || release.apk == null || isBusy) return;
    _error = null;
    _progress = null;
    _status = UpdateStatus.downloading;
    notifyListeners();

    try {
      final result = await _updater.install(release, onProgress: (value) {
        _progress = value;
        notifyListeners();
      });
      _status = result == InstallResult.needsPermission ? UpdateStatus.needsPermission : UpdateStatus.installing;
    } catch (e, st) {
      talker.error('No se pudo actualizar', e, st);
      _status = UpdateStatus.error;
      _error = e is UpdateException ? e.message : 'No se pudo preparar el APK. Vuelve a intentarlo.';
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
