import 'dart:convert';

import 'client_config.dart';
import 'transport.dart';

/// Las peticiones a YouTube que hace Argos, con los mismos cuerpos y cabeceras que el lado nativo
/// (`YouTubeExtractor.kt`, `YouTubeWeb.kt`, `YouTubeSubtitles.kt` y `YouTubeSuggestions.kt`).
/// **Si cambia uno de esos archivos, hay que cambiar este también.**
class YouTubeApi {
  static const String _base = 'https://www.youtube.com/youtubei/v1';

  /// Valor de `params` que pide la pestaña Videos de un canal (como `YouTubeWeb.CHANNEL_VIDEOS_TAB`).
  static const String channelVideosTab = 'EgZ2aWRlb3PyBgQKAjoA';

  final Transport _transport;
  final ClientConfig config;

  YouTubeApi(this._transport, this.config);

  /// `player` con IOS_PRODUCER: el análisis de un video (formatos con URL directa).
  Future<Reply> analyze(String videoId) {
    final c = config.constants(YouTubeClient.iosProducer);
    final body = {
      'context': {
        'client': {
          'clientName': 'IOS_PRODUCER',
          'clientVersion': c['VERSION'],
          'deviceMake': 'Apple',
          'deviceModel': c['DEVICE_MODEL'],
          'userAgent': config.userAgent(YouTubeClient.iosProducer),
          'osName': 'iPhone',
          'osVersion': c['OS_VERSION'],
          'hl': 'en',
          'timeZone': 'UTC',
          'utcOffsetMinutes': 0,
        },
      },
      'videoId': videoId,
      'playbackContext': {
        'contentPlaybackContext': {'html5Preference': 'HTML5_PREF_WANTS'},
      },
      'contentCheckOk': true,
      'racyCheckOk': true,
    };
    return _post(YouTubeClient.iosProducer, 'player', body);
  }

  /// `player` con IOS: la lista de subtítulos.
  Future<Reply> subtitleTracks(String videoId) {
    final c = config.constants(YouTubeClient.ios);
    final body = {
      'context': {
        'client': {
          'clientName': 'IOS',
          'clientVersion': c['VERSION'],
          'deviceMake': 'Apple',
          'deviceModel': c['DEVICE_MODEL'],
          'userAgent': config.userAgent(YouTubeClient.ios),
          'osName': 'iPhone',
          'osVersion': c['OS_VERSION'],
          'hl': 'es',
          'gl': 'CO',
        },
      },
      'videoId': videoId,
      'contentCheckOk': true,
      'racyCheckOk': true,
    };
    return _post(YouTubeClient.ios, 'player', body);
  }

  Future<Reply> search(String query) => _web('search', {'query': query});

  Future<Reply> channelVideos(String channelId) => _web('browse', {'browseId': channelId, 'params': channelVideosTab});

  Future<Reply> watchNext(String videoId) => _web('next', {'videoId': videoId});

  /// Continuación de `next`: relacionados y comentarios.
  Future<Reply> watchMore(String token) => _web('next', {'continuation': token});

  /// Autocompletado de la búsqueda.
  Future<Reply> suggestions(String query) => _transport.send(
        'GET',
        Uri.parse('https://suggestqueries.google.com/complete/search?client=firefox&ds=yt&hl=es&q=${Uri.encodeQueryComponent(query)}'),
      );

  /// Un trozo del principio de un stream con la cabecera del cliente que lo pidió: comprueba que
  /// la URL que dio YouTube sirve de verdad (`DirectDownloader` pide por bloques con `Range`).
  Future<Reply> streamHead(String url) => _transport.send('GET', Uri.parse(url), headers: {
        'User-Agent': config.userAgent(YouTubeClient.iosProducer),
        'Range': 'bytes=0-1023',
      });

  /// El texto VTT de una pista, desde la dirección firmada que da YouTube.
  Future<Reply> subtitleVtt(String url) => _transport.send(
        'GET',
        Uri.parse(url.contains('fmt=') ? url : '$url&fmt=vtt'),
        headers: {'User-Agent': config.userAgent(YouTubeClient.ios)},
      );

  Future<Reply> _web(String endpoint, Map<String, Object?> body) {
    final c = config.constants(YouTubeClient.web);
    return _post(YouTubeClient.web, endpoint, {
      ...body,
      'context': {
        'client': {'clientName': 'WEB', 'clientVersion': c['VERSION'], 'hl': 'es', 'gl': 'CO'},
      },
    });
  }

  Future<Reply> _post(YouTubeClient client, String endpoint, Map<String, Object?> body) {
    final c = config.constants(client);
    return _transport.send(
      'POST',
      Uri.parse('$_base/$endpoint?prettyPrint=false'),
      headers: {
        'User-Agent': config.userAgent(client),
        'Content-Type': 'application/json',
        'X-Youtube-Client-Name': c['ID']!,
        'X-Youtube-Client-Version': c['VERSION']!,
        'Origin': 'https://www.youtube.com',
      },
      body: jsonEncode(body),
    );
  }
}
