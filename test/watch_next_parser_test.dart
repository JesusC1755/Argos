import 'dart:convert';
import 'dart:io';

import 'package:argos/infrastructure/youtube/watch_next_parser.dart';
import 'package:flutter_test/flutter_test.dart';

/// Con la forma de la respuesta real de `next`: el dueño cuelga de `videoSecondaryInfoRenderer`.
Map<String, dynamic> _response({Map<String, dynamic>? owner}) => {
      'contents': {
        'twoColumnWatchNextResults': {
          'results': {
            'results': {
              'contents': [
                {'videoPrimaryInfoRenderer': {}},
                {
                  'videoSecondaryInfoRenderer': {
                    'owner': {'videoOwnerRenderer': owner ?? _owner()},
                  },
                },
              ],
            },
          },
        },
      },
    };

Map<String, dynamic> _owner({String name = 'Rick Astley', String? subscribers = '4,56 M de suscriptores'}) => {
      'thumbnail': {
        'thumbnails': [
          {'url': 'https://yt3.ggpht.com/a=s48', 'width': 48},
          {'url': 'https://yt3.ggpht.com/a=s176', 'width': 176},
        ],
      },
      'title': {
        'runs': [
          {
            'text': name,
            'navigationEndpoint': {
              'browseEndpoint': {'browseId': 'UCuAXFkgsw1L7xaCfnd5JJOw', 'canonicalBaseUrl': '/channel/UCuAXFkgsw1L7xaCfnd5JJOw'},
            },
          },
        ],
      },
      'navigationEndpoint': {
        'browseEndpoint': {'browseId': 'UCuAXFkgsw1L7xaCfnd5JJOw', 'canonicalBaseUrl': '/@RickAstleyYT'},
      },
      if (subscribers != null) 'subscriberCountText': {'simpleText': subscribers},
    };

void main() {
  test('lee el canal del video: id, nombre, avatar más grande, handle y suscriptores', () {
    final channel = WatchNextParser.parse(_response())!.channel;
    expect(channel.id, 'UCuAXFkgsw1L7xaCfnd5JJOw');
    expect(channel.name, 'Rick Astley');
    expect(channel.avatarUrl, 'https://yt3.ggpht.com/a=s176');
    expect(channel.handle, '@RickAstleyYT');
    expect(channel.subscribersText, '4,56 M de suscriptores');
  });

  test('un canal sin cifra de suscriptores sigue leyéndose', () {
    final channel = WatchNextParser.parse(_response(owner: _owner(subscribers: null)))!.channel;
    expect(channel.name, 'Rick Astley');
    expect(channel.subscribersText, isNull);
  });

  test('si el dueño no está donde se espera, lo busca en el resto de la respuesta', () {
    final json = {
      'otraRuta': {'videoOwnerRenderer': _owner(name: 'Otro canal')},
    };
    expect(WatchNextParser.parse(json)!.channel.name, 'Otro canal');
  });

  test('una respuesta sin canal da null', () {
    expect(WatchNextParser.parse({'contents': {}}), isNull);
    expect(WatchNextParser.parse(_response(owner: {'title': {'simpleText': 'Sin id'}})), isNull);
  });

  group('videos relacionados', () {
    /// Respuesta real de `next` con el dueño del video añadido y tres recomendados.
    Map<String, dynamic> realResponse() {
      final json = jsonDecode(File('test/fixtures/watch_next_related.json').readAsStringSync()) as Map<String, dynamic>;
      final results = (json['contents'] as Map)['twoColumnWatchNextResults'] as Map;
      results['results'] = _response()['contents']['twoColumnWatchNextResults']['results'];
      return json;
    }

    test('lee los recomendados en el orden de YouTube', () {
      final related = WatchNextParser.parse(realResponse())!.related;
      expect(related.map((v) => v.id), ['qwrrpBc7xWA', 'hwg3hkOumb8', 'JmcA9LIIXWw']);
      expect(related.first.title, 'Sandra - Maria Magdalena (Official Music Video)');
      expect(related.first.channel, 'Sandra Lauer Cretu Official');
      expect(related.first.duration, const Duration(minutes: 3, seconds: 56));
      expect(related.first.thumbnailUrl, startsWith('https://i.ytimg.com/vi/qwrrpBc7xWA/'));
    });

    test('las vistas y la fecha se leen con su unidad', () {
      final video = WatchNextParser.parse(realResponse())!.related[1];
      expect(video.channel, 'MiVa Dj');
      expect(video.viewsText, '86 visualizaciones');
      expect(video.publishedText, 'hace 4 h');
    });

    test('se descarta lo que no es un video o no tiene duración', () {
      final json = realResponse();
      final results = ((json['contents'] as Map)['twoColumnWatchNextResults'] as Map)['secondaryResults']['secondaryResults']['results'] as List;
      (results[0]['lockupViewModel'] as Map)['contentType'] = 'LOCKUP_CONTENT_TYPE_PLAYLIST';
      (results[1]['lockupViewModel'] as Map).remove('contentImage');
      expect(WatchNextParser.parse(json)!.related.map((v) => v.id), ['JmcA9LIIXWw']);
    });

    test('sin columna de recomendados la lista queda vacía', () {
      expect(WatchNextParser.parse(_response())!.related, isEmpty);
    });
  });
}
