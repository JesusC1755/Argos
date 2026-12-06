import 'package:flutter/foundation.dart';

import '../../core/logging/app_logger.dart';
import '../../domain/models/subscription_import.dart';
import '../../domain/ports/file_picker_port.dart';
import '../../infrastructure/takeout/subscriptions_csv_parser.dart';
import 'subscriptions_controller.dart';

/// Cómo terminó una importación.
enum ImportStatus {
  /// No se eligió ningún archivo.
  cancelled,

  /// El archivo no es el de suscripciones de Google Takeout; no se cambió nada.
  notTakeout,

  /// No se pudo abrir ni leer el archivo.
  unreadable,

  done,
}

class ImportResult {
  final ImportStatus status;
  final SubscriptionImport? counts;

  const ImportResult(this.status, [this.counts]);
}

/// Importa las suscripciones del archivo CSV de Google Takeout: se elige el archivo, se leen sus
/// canales y se suscribe a los que faltan. Nunca se inicia sesión en Google.
class SubscriptionsImportController extends ChangeNotifier {
  final IFilePicker _picker;
  final SubscriptionsController _subscriptions;

  SubscriptionsImportController({required IFilePicker picker, required SubscriptionsController subscriptions})
      : _picker = picker,
        _subscriptions = subscriptions;

  bool _isImporting = false;

  bool get isImporting => _isImporting;

  Future<ImportResult> run() async {
    if (_isImporting) return const ImportResult(ImportStatus.cancelled);
    _isImporting = true;
    notifyListeners();
    try {
      final String? csv;
      try {
        csv = await _picker.pickText();
      } catch (e, st) {
        talker.error('No se pudo leer el archivo de suscripciones', e, st);
        return const ImportResult(ImportStatus.unreadable);
      }
      if (csv == null) return const ImportResult(ImportStatus.cancelled);

      final channels = SubscriptionsCsvParser.parse(csv);
      return ImportResult(ImportStatus.done, await _subscriptions.importChannels(channels));
    } on FormatException {
      return const ImportResult(ImportStatus.notTakeout);
    } finally {
      _isImporting = false;
      notifyListeners();
    }
  }
}
