import 'package:argos/domain/models/channel_info.dart';
import 'package:argos/infrastructure/youtube/channel_parser.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _lockup(String id, {String? duration = '3:18', String type = 'LOCKUP_CONTENT_TYPE_VIDEO'}) => {
      'richItemRenderer': {
        'content': {
          'lockupViewModel': {
            'contentType': type,
            'contentId': id,
            'contentImage': {
              'thumbnailViewModel': {
                'image': {
                  'sources': [
                    {'url': 'https://i.ytimg.com/small.jpg'},
                    {'url': 'https://i.ytimg.com/big.jpg'},
                  ]
                },
                'overlays': [
                  {
                    'thumbnailBottomOverlayViewModel': {
                      'badges': [
                        {
                          'thumbnailBadgeViewModel': {if (duration != null) 'text': duration}
                        }
                      ]
                    }
                  }
                ],
              }
            },
            'metadata': {
              'lockupMetadataViewModel': {
                'title': {'content': 'Título $id'},
                'metadata': {
                  'contentMetadataViewModel': {
                    'metadataRows': [
                      {
                        'metadataParts': [
                          {
                            'text': {'content': '3,4 M de visualizaciones'}
                          },
                          {
                            'text': {'content': 'hace 3 días'}
                          },
                        ]
                      }
                    ]
                  }
                },
              }
            },
          }
        }
      }
    };

Map<String, dynamic> _command(String token) => {
      'continuationEndpoint': {
        'continuationCommand': {'token': token}
      }
    };

Map<String, dynamic> _page() => {
      'header': {
        'pageHeaderViewModel': {
          'title': {
            'dynamicTextViewModel': {
              'text': {'content': 'Ryan Castro'}
            }
          },
          'image': {
            'decoratedAvatarViewModel': {
              'avatar': {
                'avatarViewModel': {
                  'image': {
                    'sources': [
                      {'url': 'https://yt3/s72'},
                      {'url': 'https://yt3/s160'},
                    ]
                  }
                }
              }
            }
          },
          'metadata': {
            'contentMetadataViewModel': {
              'metadataRows': [
                {
                  'metadataParts': [
                    {
                      'text': {'content': '@elcantante'}
                    }
                  ]
                },
                {
                  'metadataParts': [
                    {
                      'text': {'content': '4,78 M de suscriptores'}
                    },
                    {
                      'text': {'content': '236 vídeos'}
                    },
                  ]
                },
              ]
            }
          },
        }
      },
      'contents': [
        _lockup('abc'),
        _lockup('directo', duration: null),
        _lockup('lista', type: 'LOCKUP_CONTENT_TYPE_PLAYLIST'),
        _lockup('def'),
        {'continuationItemRenderer': _command('TOKEN-SIGUIENTE')},
        {'continuationItemRenderer': _command('TOKEN-OTRA-PESTAÑA')},
      ],
    };

void main() {
  group('ChannelParser.parseHeader', () {
    test('lee nombre, avatar, handle y suscriptores', () {
      final info = ChannelParser.parseHeader(_page(), 'UC1')!;
      expect(info.id, 'UC1');
      expect(info.name, 'Ryan Castro');
      expect(info.avatarUrl, 'https://yt3/s160');
      expect(info.handle, '@elcantante');
      expect(info.subscribersText, '4,78 M de suscriptores');
    });

    test('sin cabecera nueva usa channelMetadataRenderer', () {
      final info = ChannelParser.parseHeader({
        'metadata': {
          'channelMetadataRenderer': {
            'title': 'Canal viejo',
            'avatar': {
              'thumbnails': [
                {'url': 'https://yt3/old'}
              ]
            }
          }
        }
      }, 'UC1')!;
      expect(info.name, 'Canal viejo');
      expect(info.avatarUrl, 'https://yt3/old');
      expect(info.handle, isNull);
    });

    test('sin nombre no hay cabecera', () {
      expect(ChannelParser.parseHeader({}, 'UC1'), isNull);
    });
  });

  group('ChannelParser.parseVideos', () {
    const channel = ChannelInfo(id: 'UC1', name: 'Ryan Castro');

    test('lee los videos con el canal de la cabecera y descarta directos y listas', () {
      final page = ChannelParser.parseVideos(_page(), channel);
      expect(page.items.map((v) => v.id), ['abc', 'def']);
      final first = page.items.first;
      expect(first.title, 'Título abc');
      expect(first.channel, 'Ryan Castro');
      expect(first.channelId, 'UC1');
      expect(first.duration, const Duration(minutes: 3, seconds: 18));
      expect(first.viewsText, '3,4 M de visualizaciones');
      expect(first.publishedText, 'hace 3 días');
      expect(first.thumbnailUrl, 'https://i.ytimg.com/big.jpg');
    });

    test('el token de paginación es el primer continuationItemRenderer', () {
      expect(ChannelParser.parseVideos(_page(), channel).nextToken, 'TOKEN-SIGUIENTE');
    });

    test('las páginas siguientes llegan en otra estructura y se leen igual', () {
      final page = ChannelParser.parseVideos({
        'onResponseReceivedActions': [
          {
            'appendContinuationItemsAction': {
              'continuationItems': [_lockup('ghi')]
            }
          }
        ]
      }, channel);
      expect(page.items.map((v) => v.id), ['ghi']);
      expect(page.nextToken, isNull);
    });
  });

  group('canal que ya no existe', () {
    test('un aviso de error sin cabecera lo marca como no disponible', () {
      final json = {
        'alerts': [
          {
            'alertRenderer': {
              'type': 'ERROR',
              'text': {'simpleText': 'Este canal no existe.'},
            },
          },
        ],
      };
      expect(ChannelParser.isUnavailable(json), isTrue);
    });

    test('con cabecera no, aunque haya un aviso', () {
      final json = {
        'header': {
          'pageHeaderRenderer': {
            'content': {
              'pageHeaderViewModel': {'title': 'x'},
            },
          },
        },
        'alerts': [
          {
            'alertRenderer': {'type': 'ERROR'},
          },
        ],
      };
      expect(ChannelParser.isUnavailable(json), isFalse);
    });

    test('una respuesta vacía no es un canal borrado: puede ser un fallo pasajero', () {
      expect(ChannelParser.isUnavailable({}), isFalse);
    });
  });
}
