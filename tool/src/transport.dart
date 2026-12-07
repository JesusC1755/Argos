import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Respuesta HTTP ya leída.
class Reply {
  final int status;
  final String body;

  const Reply(this.status, this.body);
}

/// Las peticiones HTTP, para poder sustituirlas por respuestas guardadas en las pruebas.
abstract class Transport {
  /// Lanza [SocketException] o [TimeoutException] si no hay red o se agota el tiempo.
  Future<Reply> send(String method, Uri url, {Map<String, String> headers = const {}, String? body});
}

/// Peticiones reales con `dart:io`, con una pausa entre ellas para no pedir a YouTube más de la
/// cuenta (son pocas, pero seguidas desde una misma IP).
class IoTransport implements Transport {
  final Duration pause;
  final Duration timeout;
  final HttpClient _client = HttpClient();
  var _first = true;

  IoTransport({this.pause = const Duration(seconds: 1), this.timeout = const Duration(seconds: 20)}) {
    _client.connectionTimeout = timeout;
  }

  @override
  Future<Reply> send(String method, Uri url, {Map<String, String> headers = const {}, String? body}) async {
    if (!_first) await Future<void>.delayed(pause);
    _first = false;
    final request = await _client.openUrl(method, url).timeout(timeout);
    headers.forEach(request.headers.set);
    if (body != null) request.add(utf8.encode(body));
    final response = await request.close().timeout(timeout);
    // Un trozo de video (Range) no es texto: los bytes que no lo son se toleran, solo importa el estado.
    final text = await response.transform(const Utf8Decoder(allowMalformed: true)).join().timeout(timeout);
    return Reply(response.statusCode, text);
  }

  void close() => _client.close(force: true);
}
