import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/src/checks.dart';
import '../../tool/src/client_config.dart';
import '../../tool/src/report.dart';
import '../../tool/src/transport.dart';
import '../../tool/src/verdict.dart';
import '../../tool/src/youtube_api.dart';
import 'fake_transport.dart';

String _file(String name) => File('test/fixtures/$name').readAsStringSync();

Reply _json(Object body, [int status = 200]) => Reply(status, jsonEncode(body));

/// Un `player` que da lo mínimo que exige el análisis.
Map<String, Object?> get _player => {
      'playabilityStatus': {'status': 'OK'},
      'streamingData': {
        'adaptiveFormats': [
          {'url': 'https://v.example/video', 'mimeType': 'video/mp4; codecs="avc1.640028"'},
          {'url': 'https://v.example/audio', 'mimeType': 'audio/mp4; codecs="mp4a.40.2"'},
        ],
      },
    };

void main() {
  late FakeTransport transport;
  late CheckContext ctx;

  setUp(() {
    transport = FakeTransport();
    ctx = CheckContext(api: YouTubeApi(transport, ClientConfig.read()));
  });

  Future<CheckResult> run(String id) async => (await runChecks(ctx, only: {id})).single;

  group('analysis', () {
    test('OK con video H.264, audio AAC y un stream que responde', () async {
      transport.whenContains('IOS_PRODUCER', _json(_player));
      transport.whenContains('v.example/video', const Reply(206, 'bytes'));
      final result = await run('analysis');
      expect(result.verdict, Verdict.ok, reason: result.detail);
      expect(result.detail, contains('206'));
    });

    test('pide el análisis al endpoint player de YouTube', () async {
      transport.whenContains('IOS_PRODUCER', _json(_player));
      transport.whenContains('v.example/video', const Reply(206, ''));
      await run('analysis');
      expect(transport.requests.first, startsWith('POST https://www.youtube.com/youtubei/v1/player'));
    });

    test('404 de YouTube = cliente rechazado', () async {
      transport.whenContains('IOS_PRODUCER', const Reply(404, '{}'));
      expect((await run('analysis')).verdict, Verdict.clientRejected);
    });

    test('400 y 403 también', () async {
      for (final status in [400, 403]) {
        transport = FakeTransport()..whenContains('IOS_PRODUCER', Reply(status, '{"error":{}}'));
        ctx = CheckContext(api: YouTubeApi(transport, ClientConfig.read()));
        expect((await run('analysis')).verdict, Verdict.clientRejected, reason: '$status');
      }
    });

    test('429 es inconcluso, no un fallo', () async {
      transport.whenContains('IOS_PRODUCER', const Reply(429, ''));
      final result = await run('analysis');
      expect(result.verdict, Verdict.inconclusive);
      expect(result.verdict.isFailure, isFalse);
    });

    test('«confirma que no eres un bot» es inconcluso', () async {
      transport.whenContains(
        'IOS_PRODUCER',
        _json({
          'playabilityStatus': {'status': 'LOGIN_REQUIRED', 'reason': "Sign in to confirm you're not a bot"},
        }),
      );
      expect((await run('analysis')).verdict, Verdict.inconclusive);
    });

    test('un video no disponible por otra razón es inconcluso, no culpa del cliente', () async {
      transport.whenContains(
        'IOS_PRODUCER',
        _json({
          'playabilityStatus': {'status': 'UNPLAYABLE', 'reason': 'Video no disponible en tu país'},
        }),
      );
      expect((await run('analysis')).verdict, Verdict.inconclusive);
    });

    test('sin formatos H.264 es un fallo de estructura y guarda la respuesta', () async {
      final noVideo = _player;
      ((noVideo['streamingData'] as Map)['adaptiveFormats'] as List).removeAt(0);
      transport.whenContains('IOS_PRODUCER', _json(noVideo));
      final result = await run('analysis');
      expect(result.verdict, Verdict.structure);
      expect(result.raw, isNotNull);
    });

    test('un stream que da 403 es cliente rechazado', () async {
      transport.whenContains('IOS_PRODUCER', _json(_player));
      transport.whenContains('v.example/video', const Reply(403, ''));
      expect((await run('analysis')).verdict, Verdict.clientRejected);
    });
  });

  group('search', () {
    test('OK con la tarjeta del canal de un artista', () async {
      transport.whenContains('/search', Reply(200, _file('search_official_card.json')));
      final result = await run('search');
      expect(result.verdict, Verdict.ok, reason: result.detail);
    });

    test('sin la tarjeta del canal es un fallo de estructura', () async {
      transport.whenContains('/search', Reply(200, _file('search_no_channel.json')));
      final result = await run('search');
      expect(result.verdict, Verdict.structure);
      expect(result.detail, contains('tarjeta'));
    });

    test('una respuesta que no es JSON es un fallo de estructura', () async {
      transport.whenContains('/search', const Reply(200, '<html>'));
      expect((await run('search')).verdict, Verdict.structure);
    });

    test('una respuesta vacía no da videos: estructura', () async {
      transport.whenContains('/search', _json({}));
      expect((await run('search')).verdict, Verdict.structure);
    });
  });

  group('subtitles', () {
    Map<String, Object?> captions() => {
          'playabilityStatus': {'status': 'OK'},
          'captions': {'playerCaptionsTracklistRenderer': jsonDecode(_file('subtitle_tracks.json'))},
        };

    test('OK con pistas, traducciones y un VTT que se lee', () async {
      transport.whenContains('"clientName":"IOS"', _json(captions()));
      transport.whenContains('api/timedtext', Reply(200, _file('subtitles_manual.vtt')));
      final result = await run('subtitles');
      expect(result.verdict, Verdict.ok, reason: result.detail);
    });

    test('sin idiomas de traducción es estructura', () async {
      final tracklist = jsonDecode(_file('subtitle_tracks.json')) as Map<String, dynamic>..remove('translationLanguages');
      transport.whenContains('"clientName":"IOS"', _json({'playabilityStatus': {'status': 'OK'}, 'captions': {'playerCaptionsTracklistRenderer': tracklist}}));
      transport.whenContains('api/timedtext', Reply(200, _file('subtitles_manual.vtt')));
      expect((await run('subtitles')).verdict, Verdict.structure);
    });

    test('un video sin captions es estructura', () async {
      transport.whenContains('"clientName":"IOS"', _json({'playabilityStatus': {'status': 'OK'}}));
      expect((await run('subtitles')).verdict, Verdict.structure);
    });
  });

  group('suggestions', () {
    test('OK', () async {
      transport.whenContains('suggestqueries', const Reply(200, '["shakira",["shakira waka waka","shakira bzrp"]]'));
      expect((await run('suggestions')).verdict, Verdict.ok);
    });

    test('lista vacía: estructura', () async {
      transport.whenContains('suggestqueries', const Reply(200, '["shakira",[]]'));
      expect((await run('suggestions')).verdict, Verdict.structure);
    });
  });

  group('red', () {
    test('sin red o con el tiempo agotado es inconcluso', () async {
      for (final error in <Object>[const SocketException('sin red'), TimeoutException('lento')]) {
        transport = FakeTransport()..whenContains('suggestqueries', error);
        ctx = CheckContext(api: YouTubeApi(transport, ClientConfig.read()));
        expect((await run('suggestions')).verdict, Verdict.inconclusive, reason: '$error');
      }
    });
  });

  group('runChecks', () {
    test('el diagnóstico habitual omite la prueba de referencia de IOS_PRODUCER', () async {
      transport.on((_, __, ___) => true, const Reply(500, ''));
      final results = await runChecks(ctx);
      expect(results.map((r) => r.id), ['search', 'channel', 'watch', 'comments', 'subtitles', 'suggestions']);
    });

    test('una comprobación que falla no impide las demás, y «comments» se omite sin el token de «watch»', () async {
      transport.whenContains('"videoId":"dQw4w9WgXcQ"', const Reply(500, ''));
      transport.whenContains('suggestqueries', const Reply(200, '["x",["a"]]'));
      transport.whenContains('/search', const Reply(500, ''));
      transport.whenContains('/browse', const Reply(500, ''));
      final results = await runChecks(ctx, only: {'watch', 'comments', 'suggestions'});
      expect(results.map((r) => '${r.id}:${r.verdict.name}'), ['watch:inconclusive', 'comments:skipped', 'suggestions:ok']);
    });

    test('«only» limita lo que se ejecuta', () async {
      transport.whenContains('suggestqueries', const Reply(200, '["x",["a"]]'));
      final results = await runChecks(ctx, only: {'suggestions'});
      expect(results, hasLength(1));
      expect(transport.requests, hasLength(1));
    });
  });

  group('Report', () {
    CheckResult r(Verdict v) => CheckResult('x', v, 'detalle');

    test('el código de salida distingue fallo, inconcluso y todo bien', () {
      expect(Report([r(Verdict.ok), r(Verdict.skipped)]).exitCode, 0);
      expect(Report([r(Verdict.ok), r(Verdict.inconclusive)]).exitCode, 2);
      expect(Report([r(Verdict.inconclusive), r(Verdict.structure)]).exitCode, 1);
      expect(Report([r(Verdict.clientRejected)]).exitCode, 1);
    });

    test('la tabla en Markdown y el JSON llevan cada comprobación', () {
      final report = Report([CheckResult('search', Verdict.structure, 'a | b')]);
      expect(report.toMarkdown(), contains('| `search` | ESTRUCTURA | a \\| b |'));
      final decoded = jsonDecode(report.toJson()) as Map<String, dynamic>;
      expect(decoded['exitCode'], 1);
      expect((decoded['results'] as List).single['verdict'], 'structure');
    });
  });
}
