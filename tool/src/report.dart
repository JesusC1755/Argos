import 'dart:convert';

import 'verdict.dart';

/// El resultado de una ejecución: tabla para leer, JSON para las máquinas y código de salida.
class Report {
  final List<CheckResult> results;

  const Report(this.results);

  bool get hasFailures => results.any((r) => r.verdict.isFailure);
  bool get hasRejectedClient => results.any((r) => r.verdict == Verdict.clientRejected);
  bool get hasStructure => results.any((r) => r.verdict == Verdict.structure);
  bool get hasInconclusive => results.any((r) => r.verdict == Verdict.inconclusive);

  /// 0 todo bien, 1 hay fallos de Argos, 2 solo hay comprobaciones inconclusas.
  int get exitCode => hasFailures ? 1 : (hasInconclusive ? 2 : 0);

  String get summary {
    final failed = results.where((r) => r.verdict.isFailure).length;
    final inconclusive = results.where((r) => r.verdict == Verdict.inconclusive).length;
    if (failed > 0) return '$failed comprobación(es) con fallo${inconclusive > 0 ? ' y $inconclusive inconclusa(s)' : ''}';
    if (inconclusive > 0) return '$inconclusive comprobación(es) inconclusa(s): YouTube no respondió; no es un fallo de Argos';
    return 'Todo en orden';
  }

  String toText() {
    final width = results.map((r) => r.id.length).fold<int>(0, (a, b) => a > b ? a : b);
    final lines = [
      for (final r in results) '${r.verdict == Verdict.ok ? '✓' : (r.verdict.isFailure ? '✗' : '?')} ${r.id.padRight(width)}  ${r.verdict.label.padRight(17)} ${r.detail}',
      '',
      summary,
    ];
    return lines.join('\n');
  }

  String toMarkdown() {
    final rows = [
      '| Comprobación | Resultado | Detalle |',
      '|---|---|---|',
      for (final r in results) '| `${r.id}` | ${r.verdict.label} | ${r.detail.replaceAll('|', '\\|').replaceAll('\n', ' ')} |',
    ];
    return '${rows.join('\n')}\n\n$summary\n';
  }

  String toJson() => const JsonEncoder.withIndent('  ').convert({
        'summary': summary,
        'exitCode': exitCode,
        'results': [for (final r in results) r.toJson()],
      });
}
