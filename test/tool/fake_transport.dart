import '../../tool/src/transport.dart';

/// Respuestas fijas para las herramientas de `tool/`: la primera regla que cuadra con el método,
/// la dirección y el cuerpo. Una petición sin regla es un error de la prueba.
class FakeTransport implements Transport {
  final List<(bool Function(String method, Uri url, String? body), Object)> _rules = [];
  final requests = <String>[];

  /// [reply] es una [Reply] o un error que se lanza (p. ej. un `SocketException`).
  void on(bool Function(String method, Uri url, String? body) matches, Object reply) => _rules.add((matches, reply));

  /// Atajo: responde a las peticiones cuya dirección y cuerpo contienen [text].
  void whenContains(String text, Object reply) => on((m, url, body) => '$url ${body ?? ''}'.contains(text), reply);

  @override
  Future<Reply> send(String method, Uri url, {Map<String, String> headers = const {}, String? body}) async {
    requests.add('$method $url');
    for (final (matches, reply) in _rules) {
      if (matches(method, url, body)) {
        if (reply is Reply) return reply;
        throw reply;
      }
    }
    throw StateError('Sin respuesta preparada para $method $url');
  }
}
