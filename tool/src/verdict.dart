import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'transport.dart';

/// Cómo terminó una comprobación. Solo [clientRejected] y [structure] son fallos de Argos:
/// [inconclusive] es YouTube (o la red) negándose a responder y no debe dar falsas alarmas.
enum Verdict {
  ok('OK'),

  /// YouTube rechazó la versión del cliente: se arregla con las constantes de `YouTubeClients.kt`.
  clientRejected('CLIENTE RECHAZADO'),

  /// YouTube respondió bien, pero el parser o lo que se esperaba ya no cuadra: hay que tocar un parser.
  structure('ESTRUCTURA'),

  /// 429, «confirma que no eres un bot», red caída o tiempo agotado: no se sabe.
  inconclusive('INCONCLUSO'),

  /// No se pudo probar porque falló antes lo que necesitaba.
  skipped('OMITIDO');

  final String label;

  const Verdict(this.label);

  bool get isFailure => this == clientRejected || this == structure;
}

/// Una comprobación que no pasó, con su veredicto; [raw] es la respuesta que la causó (para guardarla).
class CheckFailure implements Exception {
  final Verdict verdict;
  final String message;
  final String? raw;

  const CheckFailure(this.verdict, this.message, {this.raw});

  @override
  String toString() => message;
}

class CheckResult {
  final String id;
  final Verdict verdict;
  final String detail;
  final String? raw;

  const CheckResult(this.id, this.verdict, this.detail, {this.raw});

  Map<String, Object?> toJson() => {'id': id, 'verdict': verdict.name, 'detail': detail};
}

/// Lee el cuerpo de una respuesta del API de YouTube como JSON y reparte los fallos conocidos.
class Classify {
  static final RegExp _bot = RegExp(r"not a bot|sign in to confirm|LOGIN_REQUIRED", caseSensitive: false);
  static final RegExp _outdated = RegExp(r'update|version|no longer supported|not supported|upgrade', caseSensitive: false);

  /// El JSON de [reply], o lanza [CheckFailure] con el veredicto que toque.
  static Map<String, dynamic> json(Reply reply) {
    final status = reply.status;
    if (status == 429) throw const CheckFailure(Verdict.inconclusive, 'HTTP 429 (YouTube limita las peticiones)');
    // En una respuesta 200 esas palabras pueden salir en cualquier texto: allí lo dice `playability`.
    if (status != 200 && _bot.hasMatch(reply.body)) {
      throw const CheckFailure(Verdict.inconclusive, 'YouTube pide confirmar que no es un bot');
    }
    // Con una versión de cliente que ya no conoce, YouTube responde 404 (comprobado con versiones
    // absurdas); 400 y 403 son el rechazo habitual de una petición mal formada o no permitida.
    if (status == 400 || status == 403 || status == 404) {
      throw CheckFailure(Verdict.clientRejected, 'HTTP $status: YouTube rechaza la petición', raw: reply.body);
    }
    if (status != 200) throw CheckFailure(Verdict.inconclusive, 'HTTP $status');
    try {
      final decoded = jsonDecode(reply.body);
      if (decoded is Map<String, dynamic>) return decoded;
    } on FormatException {
      // cae al fallo de estructura
    }
    throw CheckFailure(Verdict.structure, 'La respuesta no es un JSON', raw: reply.body);
  }

  /// Texto (VTT, sugerencias, un trozo de stream): solo importa que el estado sea el esperado.
  static void status(Reply reply, {required Set<int> expected, required String what}) {
    if (expected.contains(reply.status)) return;
    if (reply.status == 429) throw CheckFailure(Verdict.inconclusive, '$what: HTTP 429');
    if (reply.status == 400 || reply.status == 403) {
      throw CheckFailure(Verdict.clientRejected, '$what: HTTP ${reply.status}', raw: reply.body);
    }
    throw CheckFailure(Verdict.inconclusive, '$what: HTTP ${reply.status}');
  }

  /// `playabilityStatus` de un `player`: OK, o el veredicto que corresponda a su motivo.
  static void playability(Map<String, dynamic> json) {
    final playability = json['playabilityStatus'];
    final status = playability is Map ? playability['status'] : null;
    if (status == 'OK') return;
    final reason = playability is Map ? '${playability['reason'] ?? ''}' : '';
    if (_bot.hasMatch('$status $reason')) throw const CheckFailure(Verdict.inconclusive, 'YouTube pide confirmar que no es un bot');
    final verdict = _outdated.hasMatch(reason) ? Verdict.clientRejected : Verdict.inconclusive;
    throw CheckFailure(verdict, 'playabilityStatus $status: $reason', raw: jsonEncode(json));
  }

  /// Un fallo de red o un tiempo agotado no son culpa de Argos.
  static CheckResult? network(String id, Object error) {
    if (error is SocketException || error is TimeoutException || error is HandshakeException || error is HttpException) {
      return CheckResult(id, Verdict.inconclusive, 'Sin respuesta: $error');
    }
    return null;
  }
}
