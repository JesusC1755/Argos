import 'dart:io';

import 'src/checks.dart';
import 'src/client_config.dart';
import 'src/report.dart';
import 'src/transport.dart';
import 'src/youtube_api.dart';

/// Comprueba contra YouTube real que Argos sigue entendiendo sus respuestas: hace unas diez
/// peticiones (con pausa entre ellas), las pasa por los parsers reales y exige lo mínimo que las
/// pantallas necesitan.
///
///   dart run tool/live_check.dart [--json] [--only=analysis,search] [--save-failures=<carpeta>]
///                                 [--json-file=<archivo>] [--markdown-file=<archivo>]
///
/// Con --json-file y --markdown-file deja además el informe en archivos (para el workflow de GitHub).
///
/// Código de salida: 0 todo en orden, 1 hay fallos de Argos (cliente rechazado o estructura),
/// 2 solo hay comprobaciones inconclusas (YouTube limita, pide «no eres un bot» o no hay red).
Future<void> main(List<String> args) async {
  final json = args.contains('--json');
  final only = _option(args, '--only')?.split(',').toSet();
  final saveTo = _option(args, '--save-failures');
  final jsonFile = _option(args, '--json-file');
  final markdownFile = _option(args, '--markdown-file');
  final configPath = _option(args, '--config') ?? ClientConfig.defaultPath;

  if (only != null) {
    final unknown = only.difference(checks.map((c) => c.id).toSet());
    if (unknown.isNotEmpty) {
      stderr.writeln('Comprobación desconocida: ${unknown.join(', ')}. Hay: ${checks.map((c) => c.id).join(', ')}');
      exit(64);
    }
  }

  final transport = IoTransport();
  try {
    final api = YouTubeApi(transport, ClientConfig.read(configPath));
    final report = Report(await runChecks(CheckContext(api: api), only: only));
    if (saveTo != null) _saveFailures(report, saveTo);
    if (jsonFile != null) File(jsonFile).writeAsStringSync(report.toJson());
    if (markdownFile != null) File(markdownFile).writeAsStringSync(report.toMarkdown());
    stdout.writeln(json ? report.toJson() : report.toText());
    exitCode = report.exitCode;
  } finally {
    transport.close();
  }
}

String? _option(List<String> args, String name) {
  for (final arg in args) {
    if (arg.startsWith('$name=')) return arg.substring(name.length + 1);
  }
  return null;
}

/// Guarda la respuesta cruda de cada fallo para poder rehacer el parser o el fixture.
void _saveFailures(Report report, String directory) {
  final failures = report.results.where((r) => r.verdict.isFailure && r.raw != null).toList();
  if (failures.isEmpty) return;
  Directory(directory).createSync(recursive: true);
  for (final result in failures) {
    File('$directory/${failureFileName(result)}').writeAsStringSync(prettyIfJson(result.raw!));
  }
  stderr.writeln('Respuestas de los fallos guardadas en $directory');
}
