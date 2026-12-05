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
}
