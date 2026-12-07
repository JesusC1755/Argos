import 'client_config.dart';

/// Lee de `yt_dlp/extractor/youtube/_base.py` los datos de los clientes que usa Argos
/// (`INNERTUBE_CLIENTS`: `web`, `ios` e `ios_producer`) con los nombres de constante de
/// `YouTubeClients.kt`.
class YtDlpClients {
  static const String rawUrl = 'https://raw.githubusercontent.com/yt-dlp/yt-dlp/master/yt_dlp/extractor/youtube/_base.py';

  /// Cada entrada empieza con 4 espacios y su nombre; acaba en la siguiente entrada o comentario.
  static final RegExp _entry = RegExp(r"^    '(\w+)': \{\n(.*?)(?=^    ['#]|^\})", multiLine: true, dotAll: true);

  static final Map<String, RegExp> _fields = {
    'VERSION': RegExp(r"'clientVersion':\s*'([^']+)'"),
    'DEVICE_MODEL': RegExp(r"'deviceModel':\s*'([^']+)'"),
    'OS_VERSION': RegExp(r"'osVersion':\s*'([^']+)'"),
    'ID': RegExp(r"'INNERTUBE_CONTEXT_CLIENT_NAME':\s*(\d+)"),
  };

  /// Las constantes de cada cliente según yt-dlp. Lanza [FormatException] si falta un cliente o su
  /// versión: el formato de yt-dlp cambió y hay que revisarlo a mano.
  static Map<YouTubeClient, Map<String, String>> parse(String source) {
    final blocks = {for (final m in _entry.allMatches(source)) m.group(1)!: m.group(2)!};
    final result = <YouTubeClient, Map<String, String>>{};
    for (final client in YouTubeClient.values) {
      final block = blocks[client.ytDlpName];
      if (block == null) throw FormatException('yt-dlp: no se encuentra el cliente "${client.ytDlpName}"');
      final values = {
        for (final field in _fields.entries)
          if (field.value.firstMatch(block)?.group(1) case final value?) field.key: value,
      };
      if (!values.containsKey('VERSION')) throw FormatException('yt-dlp: el cliente "${client.ytDlpName}" no trae clientVersion');
      result[client] = values;
    }
    return result;
  }

  /// Lo que cambiaría en [config]: de cada cliente, las constantes que Argos tiene y que yt-dlp
  /// da con otro valor.
  static Map<YouTubeClient, Map<String, String>> differences(ClientConfig config, Map<YouTubeClient, Map<String, String>> upstream) {
    final changes = <YouTubeClient, Map<String, String>>{};
    for (final client in YouTubeClient.values) {
      final mine = config.constants(client);
      final theirs = upstream[client]!;
      final diff = {
        for (final entry in theirs.entries)
          if (mine.containsKey(entry.key) && mine[entry.key] != entry.value) entry.key: entry.value,
      };
      if (diff.isNotEmpty) changes[client] = diff;
    }
    return changes;
  }

  /// [config] con todos los [changes] aplicados.
  static ClientConfig apply(ClientConfig config, Map<YouTubeClient, Map<String, String>> changes) {
    var updated = config;
    for (final entry in changes.entries) {
      updated = updated.withChanges(entry.key, entry.value);
    }
    return updated;
  }
}
