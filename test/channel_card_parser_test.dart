import 'dart:convert';
import 'dart:io';

import 'package:argos/infrastructure/youtube/channel_card_parser.dart';
import 'package:argos/infrastructure/youtube/search_result_parser.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _fixture(String name) => jsonDecode(File('test/fixtures/$name').readAsStringSync()) as Map<String, dynamic>;

Map? _firstItem(Map<String, dynamic> json) =>
    (((json['contents'] as Map)['twoColumnSearchResultsRenderer'] as Map)['primaryContents'] as Map)['sectionListRenderer']['contents'][0]['itemSectionRenderer']['contents'][0] as Map?;

/// Quita [key] de todo el árbol (por ejemplo, el botón Suscribirse con su `subscribeEndpoint`).
void _removeKey(Object? node, String key) {
  if (node is Map) {
    node.remove(key);
    for (final value in node.values) {
      _removeKey(value, key);
    }
  } else if (node is List) {
    for (final value in node) {
      _removeKey(value, key);
    }
  }
}

void main() {
  group('tarjeta oficial de un artista (búsqueda real de «ryan castro»)', () {
    final channel = ChannelCardParser.parse(_fixture('search_official_card.json'))!;

    test('lee el id, el nombre y el avatar', () {
      expect(channel.id, 'UCU4Zw6BTodIqGYUpvlaLD5A');
      expect(channel.name, 'Ryan Castro');
      expect(channel.avatarUrl, startsWith('https://yt3.ggpht.com/'));
    });

    test('reparte el handle, los suscriptores y los videos', () {
      expect(channel.handle, '@elcantantedelghetto');
      expect(channel.subscribersText, '4,78 M de suscriptores');
      expect(channel.videoCountText, '236 vídeos');
    });

    test('solo cuenta el canal de la cabecera, no los relacionados que trae la tarjeta', () {
      final json = _fixture('search_official_card.json');
      (_firstItem(json)!['officialCardViewModel'] as Map)['contents'] = [
        {
          'otro': {
            'subscribeEndpoint': {'channelIds': ['UCotrocanalquenodebeleerse']},
          },
        },
      ];
      expect(ChannelCardParser.parse(json)!.id, 'UCU4Zw6BTodIqGYUpvlaLD5A');
    });

    test('sin botón Suscribirse toma el id del enlace al canal', () {
      final json = _fixture('search_official_card.json');
      _removeKey(json, 'subscribeEndpoint');
      _removeKey(json, 'browseEndpoint');
      final header = ((_firstItem(json)!['officialCardViewModel'] as Map)['header'] as Map)['pageHeaderViewModel'] as Map;
      header['metadata'] = {
        'contentMetadataViewModel': {
          'metadataRows': [
            {
              'metadataParts': [
                {
                  'text': {'content': '@alguien'},
                  'onTap': {
                    'browseEndpoint': {'browseId': 'UCdesdeelenlace1234567890'},
                  },
                },
              ],
            },
          ],
        },
      };
      final channel = ChannelCardParser.parse(json)!;
      expect(channel.id, 'UCdesdeelenlace1234567890');
      expect(channel.handle, '@alguien');
    });
  });

  group('canal clásico (búsqueda real de «luisito comunica»)', () {
    final channel = ChannelCardParser.parse(_fixture('search_channel_renderer.json'))!;

    test('lee el id, el nombre y el avatar completando el protocolo', () {
      expect(channel.id, 'UCECJDeK0MNapZbpaOzxrUPA');
      expect(channel.name, 'Luisito Comunica');
      expect(channel.avatarUrl, startsWith('https://yt3.googleusercontent.com/'));
    });

    test('YouTube pone el handle en el campo de suscriptores y los suscriptores en el de videos: se reparten por su contenido', () {
      expect(channel.handle, '@luisitocomunica');
      expect(channel.subscribersText, '46,1 M de suscriptores');
      expect(channel.videoCountText, isNull);
    });
  });

  group('cuando la búsqueda no es de un canal', () {
    test('un canal que aparece más abajo entre los resultados no cuenta', () {
      expect(ChannelCardParser.parse(_fixture('search_no_channel.json')), isNull);
    });

    test('una respuesta vacía o sin resultados da null', () {
      expect(ChannelCardParser.parse({}), isNull);
      expect(ChannelCardParser.parse({'contents': {}}), isNull);
    });

    test('un canal sin nombre o sin id da null', () {
      final json = _fixture('search_channel_renderer.json');
      (_firstItem(json)!['channelRenderer'] as Map).remove('channelId');
      expect(ChannelCardParser.parse(json), isNull);
    });
  });

  group('SearchResultParser', () {
    test('la primera página de un artista trae su canal y sus videos', () {
      final page = SearchResultParser.parse(_fixture('search_official_card.json'));
      expect(page.featuredChannel?.name, 'Ryan Castro');
      expect(page.items, hasLength(1));
    });

    test('una búsqueda sin canal al principio no trae canal destacado', () {
      expect(SearchResultParser.parse(_fixture('search_no_channel.json')).featuredChannel, isNull);
    });
  });
}
