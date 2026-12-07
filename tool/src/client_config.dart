import 'dart:io';

/// Los tres clientes de YouTube que imita Argos, tal como están en `YouTubeClients.kt`.
enum YouTubeClient {
  web('Web', 'web'),
  iosProducer('IosProducer', 'ios_producer'),
  ios('Ios', 'ios');

  /// Nombre del `object` en `YouTubeClients.kt`.
  final String kotlinName;

  /// Nombre de la entrada en `INNERTUBE_CLIENTS` de yt-dlp.
  final String ytDlpName;

  const YouTubeClient(this.kotlinName, this.ytDlpName);
}

/// Lee y reescribe `android/.../YouTubeClients.kt`, la única fuente de las versiones de cliente.
/// El archivo tiene un formato rígido (ver su comentario): dentro de cada `object` de cliente, una
/// constante por línea con la forma `const val NOMBRE = "valor"`.
class ClientConfig {
  static const String defaultPath = 'android/app/src/main/kotlin/io/github/jesusc1755/argos/YouTubeClients.kt';

  /// Las constantes que la herramienta puede cambiar, con lo que se acepta en cada una. Nunca hay
  /// URLs ni nombres de host: solo versiones, números y modelos de dispositivo.
  static final Map<String, RegExp> editable = {
    'ID': RegExp(r'^\d{1,4}$'),
    'VERSION': RegExp(r'^\d+(\.\d+){1,4}$'),
    'DEVICE_MODEL': RegExp(r'^[A-Za-z0-9,]{3,30}$'),
    'OS_VERSION': RegExp(r'^\d+(\.\d+){1,3}[0-9A-Za-z.]{0,12}$'),
  };

  static final RegExp _object = RegExp(r'^    object (\w+) \{\n(.*?)^    \}', multiLine: true, dotAll: true);
  static final RegExp _constant = RegExp(r'const val (\w+)\s*=\s*"([^"]*)"');

  final String source;

  ClientConfig(this.source);

  factory ClientConfig.read([String path = defaultPath]) => ClientConfig(File(path).readAsStringSync());

  /// Las constantes de [client]. Lanza [FormatException] si no están o el archivo cambió de forma.
  Map<String, String> constants(YouTubeClient client) {
    final block = _block(client);
    final values = {for (final m in _constant.allMatches(block)) m.group(1)!: m.group(2)!};
    for (final key in ['ID', 'VERSION']) {
      if (!values.containsKey(key)) throw FormatException('YouTubeClients.kt: falta $key en ${client.kotlinName}');
    }
    return values;
  }

  /// `com.google.ios.youtube/20.10.4 (iPhone16,2; U; CPU iOS 18_3_2 like Mac OS X;)`. Para el
  /// cliente WEB, el de un navegador. Es el mismo texto que arma `YouTubeClients.kt`.
  String userAgent(YouTubeClient client) {
    final values = constants(client);
    if (client == YouTubeClient.web) return values['USER_AGENT']!;
    final app = client == YouTubeClient.iosProducer ? 'com.google.ios.youtubeproducer' : 'com.google.ios.youtube';
    final os = values['OS_VERSION']!.split('.').take(3).join('_');
    return '$app/${values['VERSION']} (${values['DEVICE_MODEL']}; U; CPU iOS $os like Mac OS X;)';
  }

  /// Una copia con [changes] puestos en [client]. Solo cambia constantes que ya existen y valida
  /// cada valor; lanza [FormatException] si algo no cuadra, sin cambiar nada.
  ClientConfig withChanges(YouTubeClient client, Map<String, String> changes) {
    final block = _block(client);
    var updated = block;
    for (final entry in changes.entries) {
      final rule = editable[entry.key];
      if (rule == null) throw FormatException('No se puede cambiar ${entry.key}');
      if (!rule.hasMatch(entry.value)) throw FormatException('Valor no válido para ${entry.key}: "${entry.value}"');
      final line = RegExp('(const val ${entry.key}\\s*=\\s*")[^"]*(")');
      if (!line.hasMatch(updated)) throw FormatException('YouTubeClients.kt: falta ${entry.key} en ${client.kotlinName}');
      updated = updated.replaceFirstMapped(line, (m) => '${m.group(1)}${entry.value}${m.group(2)}');
    }
    return ClientConfig(source.replaceFirst(block, updated));
  }

  void writeTo([String path = defaultPath]) => File(path).writeAsStringSync(source);

  String _block(YouTubeClient client) {
    for (final match in _object.allMatches(source)) {
      if (match.group(1) == client.kotlinName) return match.group(2)!;
    }
    throw FormatException('YouTubeClients.kt: no se encuentra el cliente ${client.kotlinName}');
  }
}
