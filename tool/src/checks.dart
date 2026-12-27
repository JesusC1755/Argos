import 'dart:convert';

import 'package:argos/infrastructure/youtube/channel_card_parser.dart';
import 'package:argos/infrastructure/youtube/channel_parser.dart';
import 'package:argos/infrastructure/youtube/comments_parser.dart';
import 'package:argos/infrastructure/youtube/search_result_parser.dart';
import 'package:argos/infrastructure/youtube/subtitle_tracks_parser.dart';
import 'package:argos/infrastructure/youtube/suggestions_parser.dart';
import 'package:argos/infrastructure/youtube/vtt_parser.dart';
import 'package:argos/infrastructure/youtube/watch_next_parser.dart';

import 'verdict.dart';
import 'youtube_api.dart';

/// Lo que comparten las comprobaciones y los datos que unas pasan a otras.
class CheckContext {
  final YouTubeApi api;
  final String videoId;
  final String channelId;
  final String artistQuery;

  /// Lo que `watch` encuentra y `comments` necesita.
  String? commentsToken;

  CheckContext({required this.api, this.videoId = 'dQw4w9WgXcQ', this.channelId = 'UCuAXFkgsw1L7xaCfnd5JJOw', this.artistQuery = 'shakira'});
}

/// Una comprobación: pide algo a YouTube, lo pasa por el parser real y exige lo mínimo que la
/// pantalla necesita. Lanza [CheckFailure] si no se cumple; devuelve un resumen si se cumple.
class Check {
  final String id;
  final String title;
  final Future<String> Function(CheckContext) run;
  final bool referenceOnly;

  const Check(this.id, this.title, this.run, {this.referenceOnly = false});
}

Never _structure(String message, {String? raw}) => throw CheckFailure(Verdict.structure, message, raw: raw);

void _expect(bool condition, String message, {String? raw}) {
  if (!condition) _structure(message, raw: raw);
}

/// Los parsers devuelven valores vacíos si no entienden algo, pero uno roto puede lanzar: también es estructura.
T _parsing<T>(T Function() parse, String what, String raw) {
  try {
    return parse();
  } on CheckFailure {
    rethrow;
  } catch (e) {
    throw CheckFailure(Verdict.structure, '$what: el parser falló ($e)', raw: raw);
  }
}

final List<Check> checks = [
  Check('analysis', 'Análisis de referencia (IOS_PRODUCER)', (ctx) async {
    final reply = await ctx.api.analyzeWithIosProducer(ctx.videoId);
    final json = Classify.json(reply);
    Classify.playability(json);
    final streaming = json['streamingData'];
    final formats = streaming is Map ? streaming['adaptiveFormats'] : null;
    _expect(formats is List, 'Sin streamingData.adaptiveFormats', raw: reply.body);
    final withUrl = (formats as List).whereType<Map>().where((f) => f['url'] is String).toList();
    String mime(Map f) => '${f['mimeType']}';
    final video = withUrl.where((f) => mime(f).startsWith('video/mp4') && mime(f).contains('avc1')).toList();
    final audio = withUrl.where((f) => mime(f).startsWith('audio/mp4') && mime(f).contains('mp4a')).toList();
    _expect(video.isNotEmpty, 'Sin video H.264 con URL directa', raw: reply.body);
    _expect(audio.isNotEmpty, 'Sin audio AAC con URL directa', raw: reply.body);

    final head = await ctx.api.streamHead(video.first['url'] as String);
    Classify.status(head, expected: {200, 206}, what: 'Lectura del stream');
    return '${video.length} formatos de video, ${audio.length} de audio; el stream responde ${head.status}';
  }, referenceOnly: true),
  Check('search', 'Búsqueda y tarjeta del canal (WEB)', (ctx) async {
    final reply = await ctx.api.search(ctx.artistQuery);
    final json = Classify.json(reply);
    final page = _parsing(() => SearchResultParser.parse(json), 'Resultados', reply.body);
    _expect(page.items.isNotEmpty, 'La búsqueda no da videos', raw: reply.body);
    final card = _parsing(() => ChannelCardParser.parse(json), 'Tarjeta del canal', reply.body);
    _expect(card != null, 'La búsqueda de un artista no trae su tarjeta de canal', raw: reply.body);
    return '${page.items.length} videos; tarjeta de ${card!.name}';
  }),
  Check('channel', 'Canal y sus videos (WEB)', (ctx) async {
    final reply = await ctx.api.channelVideos(ctx.channelId);
    final json = Classify.json(reply);
    final info = _parsing(() => ChannelParser.parseHeader(json, ctx.channelId), 'Cabecera del canal', reply.body);
    _expect(info != null, 'No se lee la cabecera del canal', raw: reply.body);
    final page = _parsing(() => ChannelParser.parseVideos(json, info!), 'Videos del canal', reply.body);
    _expect(page.items.isNotEmpty, 'El canal no da videos', raw: reply.body);
    return '${info!.name}: ${page.items.length} videos';
  }),
  Check('watch', 'Pantalla del video: canal, relacionados, descripción (WEB)', (ctx) async {
    final reply = await ctx.api.watchNext(ctx.videoId);
    final json = Classify.json(reply);
    final details = _parsing(() => WatchNextParser.parse(json), 'Datos del video', reply.body);
    _expect(details != null, 'No se leen los datos del video', raw: reply.body);
    _expect(details!.related.isNotEmpty, 'Sin videos relacionados', raw: reply.body);
    _expect(details.description != null, 'Sin descripción', raw: reply.body);
    _expect(details.commentsToken != null, 'Sin token de comentarios', raw: reply.body);
    ctx.commentsToken = details.commentsToken;

    var more = '';
    final token = details.relatedToken;
    if (token != null) {
      final next = await ctx.api.watchMore(token);
      final nextJson = Classify.json(next);
      final page = _parsing(() => WatchNextParser.parseMore(nextJson), 'Más relacionados', next.body);
      _expect(page.items.isNotEmpty, 'La página siguiente de relacionados está vacía', raw: next.body);
      more = ' (+${page.items.length} en la página siguiente)';
    }
    return '${details.channel.name}; ${details.related.length} relacionados$more';
  }),
  Check('comments', 'Comentarios (WEB)', (ctx) async {
    final token = ctx.commentsToken;
    if (token == null) throw const CheckFailure(Verdict.skipped, 'Sin token de comentarios (falló «watch»)');
    final reply = await ctx.api.watchMore(token);
    final json = Classify.json(reply);
    final page = _parsing(() => CommentsParser.parse(json), 'Comentarios', reply.body);
    _expect(page.comments.isNotEmpty, 'Sin comentarios', raw: reply.body);
    _expect(page.nextToken != null, 'Sin token de la página siguiente', raw: reply.body);
    return '${page.comments.length} comentarios';
  }),
  Check('subtitles', 'Subtítulos y traducciones (IOS)', (ctx) async {
    final reply = await ctx.api.subtitleTracks(ctx.videoId);
    final json = Classify.json(reply);
    Classify.playability(json);
    final tracklist = (json['captions'] is Map ? (json['captions'] as Map)['playerCaptionsTracklistRenderer'] : null);
    _expect(tracklist is Map, 'Sin lista de subtítulos (captions)', raw: reply.body);
    final tracks = _parsing(() => SubtitleTracksParser.parse(Map<String, dynamic>.from(tracklist as Map)), 'Pistas', reply.body);
    final own = tracks.where((t) => !t.isTranslation).toList();
    _expect(own.isNotEmpty, 'El video no trae pistas de subtítulos', raw: reply.body);
    _expect(tracks.any((t) => t.isTranslation), 'Sin idiomas de traducción', raw: reply.body);

    final vtt = await ctx.api.subtitleVtt(own.first.url);
    Classify.status(vtt, expected: {200}, what: 'Descarga del VTT');
    final cues = _parsing(() => VttParser.parse(vtt.body, rolling: own.first.isAutoGenerated), 'VTT', vtt.body);
    _expect(cues.isNotEmpty, 'El VTT no da subtítulos', raw: vtt.body);
    return '${own.length} pistas, ${tracks.length - own.length} traducciones; ${cues.length} líneas en la primera';
  }),
  Check('suggestions', 'Sugerencias de búsqueda', (ctx) async {
    final reply = await ctx.api.suggestions(ctx.artistQuery);
    Classify.status(reply, expected: {200}, what: 'Sugerencias');
    final options = _parsing(() => SuggestionsParser.parse(reply.body), 'Sugerencias', reply.body);
    _expect(options.isNotEmpty, 'Sin sugerencias', raw: reply.body);
    return '${options.length} sugerencias';
  }),
];

/// Ejecuta en orden las comprobaciones de [only]. Las de referencia requieren selección explícita.
Future<List<CheckResult>> runChecks(CheckContext ctx, {Set<String>? only}) async {
  final results = <CheckResult>[];
  for (final check in checks) {
    if (only == null ? check.referenceOnly : !only.contains(check.id)) continue;
    try {
      results.add(CheckResult(check.id, Verdict.ok, await check.run(ctx)));
    } on CheckFailure catch (e) {
      results.add(CheckResult(check.id, e.verdict, e.message, raw: e.raw));
    } catch (e) {
      results.add(Classify.network(check.id, e) ?? CheckResult(check.id, Verdict.structure, 'Error inesperado: $e'));
    }
  }
  return results;
}

/// Lo que se guarda de un fallo para poder arreglar el parser: la respuesta cruda.
String failureFileName(CheckResult result) => '${result.id}.json';

String prettyIfJson(String raw) {
  try {
    return const JsonEncoder.withIndent(' ').convert(jsonDecode(raw));
  } on FormatException {
    return raw;
  }
}
