import 'package:flutter/foundation.dart';

import '../../core/logging/app_logger.dart';
import '../../domain/models/share_target.dart';
import '../../domain/ports/share_port.dart';

/// Compartir un enlace. Pedir a Android la lista de apps con sus iconos tarda, así que se guarda la
/// última: el menú la enseña al instante y se refresca por detrás por si se instaló o quitó alguna app.
class ShareController extends ChangeNotifier {
  final IShare _engine;

  ShareController({required IShare engine}) : _engine = engine;

  List<ShareTarget> _targets = const [];

  /// Las apps a las que se puede enviar, con la mensajería y las redes sociales primero; vacía hasta
  /// la primera lectura.
  List<ShareTarget> get targets => _targets;

  /// Vuelve a leer las apps del teléfono. Si falla se conservan las que ya había.
  Future<void> refresh() async {
    try {
      _targets = ShareTarget.prioritized(await _engine.targets());
      notifyListeners();
    } catch (e, st) {
      talker.error('No se pudieron leer las apps para compartir', e, st);
    }
  }

  Future<void> shareTo(ShareTarget target, String text, {String? subject}) =>
      _engine.shareTo(target, text, subject: subject);

  /// Abre el selector del sistema con todas las opciones.
  Future<void> shareText(String text, {String? subject}) => _engine.shareText(text, subject: subject);
}
