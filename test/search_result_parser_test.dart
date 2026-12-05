import 'package:argos/infrastructure/youtube/search_result_parser.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _video(String id, {String? length = '3:18', String title = 'Título'}) => {
      'videoRenderer': {
        'videoId': id,
        'title': {
          'runs': [
            {'text': title}
          ]
        },
        if (length != null) 'lengthText': {'simpleText': length},
        'ownerText': {
          'runs': [
            {'text': 'Canal'}
          ]
        },
        'shortViewCountText': {'simpleText': '3,4 M de vistas'},
        'publishedTimeText': {'simpleText': 'hace 3 días'},
        'thumbnail': {
          'thumbnails': [
            {'url': 'https://i.ytimg.com/small.jpg', 'width': 168, 'height': 94},
            {'url': 'https://i.ytimg.com/big.jpg', 'width': 720, 'height': 404},
          ]
        },
      }
    };

Map<String, dynamic> _command(String token) => {
      'continuationCommand': {'token': token}
    };

/// Primera página: resultados dentro de `sectionListRenderer`, un token de filtro en el encabezado
/// (no sirve para paginar) y el `continuationItemRenderer` con el token bueno.
Map<String, dynamic> _firstPage() => {
      'header': {
        'chips': [
          {'navigationEndpoint': _command('TOKEN-FILTRO')}
        ]
      },
      'contents': {
        'twoColumnSearchResultsRenderer': {
          'primaryContents': {
            'sectionListRenderer': {
              'contents': [
                {
                  'itemSectionRenderer': {
                    'contents': [
                      _video('abc', title: 'Primero'),
                      {'shelfRenderer': {}},
                      _video('def'),
                      _video('directo', length: null),
                    ]
                  }
                },
                {
                  'continuationItemRenderer': {
                    'continuationEndpoint': _command('TOKEN-SIGUIENTE'),
                  }
                },
              ]
            }
          }
        }
      },
    };

void main() {
  group('SearchResultParser.parse', () {
    test('lee los videos con sus datos y descarta los directos', () {
      final page = SearchResultParser.parse(_firstPage());
      expect(page.items.map((v) => v.id), ['abc', 'def']);
      final first = page.items.first;
      expect(first.title, 'Primero');
      expect(first.channel, 'Canal');
      expect(first.duration, const Duration(minutes: 3, seconds: 18));
      expect(first.viewsText, '3,4 M de vistas');
      expect(first.publishedText, 'hace 3 días');
      expect(first.thumbnailUrl, 'https://i.ytimg.com/big.jpg');
      expect(first.url, 'https://www.youtube.com/watch?v=abc');
    });

    test('el token de paginación es el de continuationItemRenderer, no el de un filtro', () {
      expect(SearchResultParser.parse(_firstPage()).nextToken, 'TOKEN-SIGUIENTE');
    });

    test('las páginas siguientes llegan en otra estructura y se leen igual', () {
      final page = SearchResultParser.parse({
        'onResponseReceivedCommands': [
          {
            'appendContinuationItemsAction': {
              'continuationItems': [
                {
                  'itemSectionRenderer': {
                    'contents': [_video('ghi')]
                  }
                },
              ]
            }
          }
        ],
      });
      expect(page.items.map((v) => v.id), ['ghi']);
      expect(page.nextToken, isNull);
    });

    test('una respuesta sin resultados da una página vacía', () {
      final page = SearchResultParser.parse({});
      expect(page.items, isEmpty);
      expect(page.nextToken, isNull);
    });
  });

  group('SearchResultParser.parseDuration', () {
    test('minutos, horas y formatos inválidos', () {
      expect(SearchResultParser.parseDuration('0:45'), const Duration(seconds: 45));
      expect(SearchResultParser.parseDuration('1:02:03'), const Duration(hours: 1, minutes: 2, seconds: 3));
      expect(SearchResultParser.parseDuration('EN VIVO'), isNull);
      expect(SearchResultParser.parseDuration(null), isNull);
    });
  });
}
