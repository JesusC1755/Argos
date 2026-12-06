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
      final details = WatchNextParser.parse(_response())!;
      expect(details.related, isEmpty);
      expect(details.relatedToken, isNull);
    });

    test('cada recomendado trae el id de su canal', () {
      final related = WatchNextParser.parse(realResponse())!.related;
      expect(related.map((v) => v.channelId), everyElement(matches(RegExp(r'^UC[\w-]{22}$'))));
    });

    test('guarda el token con el que pedir más', () {
      expect(WatchNextParser.parse(realResponse())!.relatedToken, 'TOKEN_PAGINA_2');
    });

    test('sin token de continuación no hay más páginas', () {
      final json = realResponse();
      final results = ((json['contents'] as Map)['twoColumnWatchNextResults'] as Map)['secondaryResults']['secondaryResults']['results'] as List;
      results.removeLast();
      expect(WatchNextParser.parse(json)!.relatedToken, isNull);
    });
  });

  group('comentarios', () {
    /// La respuesta con el dueño del video añadido a la sección y al panel de comentarios reales.
    Map<String, dynamic> response() {
      final json = jsonDecode(
              File('test/fixtures/watch_next_comments.json').readAsStringSync())
          as Map<String, dynamic>;
      final contents = ((json['contents'] as Map)['twoColumnWatchNextResults']
          as Map)['results']['results']['contents'] as List;
      contents.addAll(_response()['contents']['twoColumnWatchNextResults']
          ['results']['results']['contents'] as List);
      return json;
    }

    test('lee el token de los comentarios y su contador', () {
      final details = WatchNextParser.parse(response())!;
      expect(details.commentsToken, 'TOKEN_COMENTARIOS_1');
      expect(details.commentsCountText, '2,4 M');
    });

    test('un video sin sección de comentarios no tiene token ni contador', () {
      final details = WatchNextParser.parse(_response())!;
      expect(details.commentsToken, isNull);
      expect(details.commentsCountText, isNull);
    });

    test('con los comentarios desactivados no hay token', () {
      final json = response();
      final contents = ((json['contents'] as Map)['twoColumnWatchNextResults']
          as Map)['results']['results']['contents'] as List;
      (contents.first['itemSectionRenderer'] as Map)['contents'] = [
        {'messageRenderer': {}},
      ];
      expect(WatchNextParser.parse(json)!.commentsToken, isNull);
    });
  });

  group('más recomendados', () {
    Map<String, dynamic> moreResponse() =>
        jsonDecode(File('test/fixtures/watch_next_more.json').readAsStringSync()) as Map<String, dynamic>;

    test('lee los videos de la continuación y el token de la siguiente', () {
      final page = WatchNextParser.parseMore(moreResponse());
      expect(page.items.map((v) => v.id), ['izGwDsrQ1eQ', 'Lrle0x_DHBM', 'znDgBy2mHbc']);
      expect(page.items.first.title, 'George Michael - Careless Whisper (Official Video)');
      expect(page.items.first.channelId, startsWith('UC'));
      expect(page.nextToken, 'TOKEN_PAGINA_3');
    });

    test('la última página no trae token', () {
      final json = moreResponse();
      final items = (json['onResponseReceivedEndpoints'] as List).first['appendContinuationItemsAction']['continuationItems'] as List;
      items.removeLast();
      expect(WatchNextParser.parseMore(json).nextToken, isNull);
    });

    test('una respuesta vacía da una página vacía', () {
      final page = WatchNextParser.parseMore({});
      expect(page.items, isEmpty);
      expect(page.nextToken, isNull);
    });
  });
}
