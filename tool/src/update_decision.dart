import 'verdict.dart';

/// Qué hacer con las versiones que propone yt-dlp, según cómo van las comprobaciones con las
/// versiones actuales ([before]) y con las propuestas ([after]).
enum UpdateAction {
  /// Con las versiones actuales no hay fallos: no se cambia nada (que yt-dlp vaya por delante no es un fallo).
  notNeeded,

  /// Las comprobaciones no pudieron decidir (límite de YouTube, red): no se toca nada.
  undecided,

  /// Las versiones propuestas arreglan lo que fallaba sin romper nada: se aplican.
  apply,

  /// Cambiar las versiones no arregla el fallo (o rompe otra cosa): hay que mirar un parser a mano.
  notFixable,
}

class UpdateDecision {
  final UpdateAction action;
  final String reason;

  const UpdateDecision(this.action, this.reason);

  /// Decide con el resultado de las comprobaciones. [force] aplica las versiones propuestas aunque
  /// no hubiera fallos, siempre que con ellas todo pase.
  static UpdateDecision decide({required List<CheckResult> before, required List<CheckResult> after, bool force = false}) {
    final failedBefore = before.where((r) => r.verdict == Verdict.clientRejected).map((r) => r.id).toSet();
    final failedAfter = after.where((r) => r.verdict.isFailure).map((r) => r.id).toSet();
    final inconclusiveAfter = after.any((r) => r.verdict == Verdict.inconclusive);

    if (failedBefore.isEmpty && !force) {
      final structure = before.where((r) => r.verdict == Verdict.structure).map((r) => r.id).toList();
      if (structure.isNotEmpty) {
        return UpdateDecision(UpdateAction.notFixable, 'No hay clientes rechazados; falla la estructura de: ${structure.join(', ')}');
      }
      if (before.any((r) => r.verdict == Verdict.inconclusive)) {
        return const UpdateDecision(UpdateAction.undecided, 'Hay comprobaciones inconclusas y ninguna con un cliente rechazado');
      }
      return const UpdateDecision(UpdateAction.notNeeded, 'Con las versiones actuales todo funciona');
    }
    if (inconclusiveAfter && failedAfter.isEmpty) {
      return const UpdateDecision(UpdateAction.undecided, 'Con las versiones propuestas hay comprobaciones inconclusas; no se puede confirmar');
    }
    if (failedAfter.isEmpty) {
      return UpdateDecision(
        UpdateAction.apply,
        failedBefore.isEmpty ? 'Con las versiones propuestas todo funciona' : 'Las versiones propuestas arreglan: ${failedBefore.join(', ')}',
      );
    }
    final stillRejected = failedAfter.intersection(failedBefore);
    final broken = failedAfter.difference(failedBefore);
    if (broken.isNotEmpty) {
      return UpdateDecision(UpdateAction.notFixable, 'Las versiones propuestas rompen: ${broken.join(', ')}');
    }
    return UpdateDecision(UpdateAction.notFixable, 'Las versiones propuestas no arreglan: ${stillRejected.join(', ')}');
  }
}
