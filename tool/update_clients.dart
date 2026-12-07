import 'dart:io';

import 'src/checks.dart';
import 'src/client_config.dart';
import 'src/report.dart';
import 'src/transport.dart';
import 'src/update_decision.dart';
import 'src/youtube_api.dart';
import 'src/ytdlp_clients.dart';

/// Arregla un cliente de YouTube rechazado: lee las versiones actuales de yt-dlp, las prueba
/// contra YouTube y SOLO si arreglan lo que falla sin romper nada, las escribe en
/// `YouTubeClients.kt`. Que yt-dlp vaya por delante no basta para cambiar nada.
///
///   dart run tool/update_clients.dart [--force] [--dry-run] [--report=<archivo.md>]
///                                     [--source=<archivo _base.py>] [--config=<YouTubeClients.kt>]
///
/// Código de salida: 0 no hace falta cambiar nada, 10 se actualizó (o se actualizaría con
/// --dry-run), 1 no se arregla con versiones (hay que revisar un parser), 2 no se pudo decidir.
Future<void> main(List<String> args) async {
  final force = args.contains('--force');
  final dryRun = args.contains('--dry-run');
  final reportPath = _option(args, '--report');
  final sourcePath = _option(args, '--source');
  final configPath = _option(args, '--config') ?? ClientConfig.defaultPath;

  final transport = IoTransport();
  try {
    final current = ClientConfig.read(configPath);
    final upstream = YtDlpClients.parse(sourcePath != null ? File(sourcePath).readAsStringSync() : await _download(transport));
    final changes = YtDlpClients.differences(current, upstream);

    final lines = <String>['# Versiones de cliente de YouTube', ''];
    if (changes.isEmpty) {
      stdout.writeln('Las versiones de Argos ya coinciden con las de yt-dlp: no hay nada que cambiar.');
      _write(reportPath, [...lines, 'Las versiones de Argos ya coinciden con las de yt-dlp.']);
      exitCode = 0;
      return;
    }
    lines.addAll(['Propuesta de yt-dlp:', '', ..._describe(current, changes), '']);
    stdout.writeln(lines.skip(2).join('\n'));

    final candidate = YtDlpClients.apply(current, changes);
    stdout.writeln('Comprobando con las versiones actuales…');
    final before = await runChecks(CheckContext(api: YouTubeApi(transport, current)));
    stdout.writeln(Report(before).toText());
    stdout.writeln('\nComprobando con las versiones propuestas…');
    final after = await runChecks(CheckContext(api: YouTubeApi(transport, candidate)));
    stdout.writeln(Report(after).toText());

    final decision = UpdateDecision.decide(before: before, after: after, force: force);
    stdout.writeln('\n${decision.reason}');
    lines.addAll([
      'Con las versiones actuales:',
      '',
      Report(before).toMarkdown(),
      'Con las versiones propuestas:',
      '',
      Report(after).toMarkdown(),
      '**${decision.reason}.**',
    ]);

    switch (decision.action) {
      case UpdateAction.apply:
        if (!dryRun) candidate.writeTo(configPath);
        stdout.writeln(dryRun ? 'Con --dry-run no se escribe nada.' : '$configPath actualizado.');
        exitCode = 10;
      case UpdateAction.notNeeded:
        exitCode = 0;
      case UpdateAction.undecided:
        exitCode = 2;
      case UpdateAction.notFixable:
        exitCode = 1;
    }
    _write(reportPath, lines);
  } on FormatException catch (e) {
    stderr.writeln('No se pudo leer: ${e.message}');
    exitCode = 1;
  } finally {
    transport.close();
  }
}

Future<String> _download(Transport transport) async {
  final reply = await transport.send('GET', Uri.parse(YtDlpClients.rawUrl));
  if (reply.status != 200) throw FormatException('yt-dlp respondió HTTP ${reply.status}');
  return reply.body;
}

List<String> _describe(ClientConfig current, Map<YouTubeClient, Map<String, String>> changes) => [
      for (final entry in changes.entries)
        for (final change in entry.value.entries)
          '- ${entry.key.kotlinName}.${change.key}: `${current.constants(entry.key)[change.key]}` → `${change.value}`',
    ];

void _write(String? path, List<String> lines) {
  if (path != null) File(path).writeAsStringSync('${lines.join('\n')}\n');
}

String? _option(List<String> args, String name) {
  for (final arg in args) {
    if (arg.startsWith('$name=')) return arg.substring(name.length + 1);
  }
  return null;
}
