import 'dart:convert';
import 'dart:io';

import 'package:argos/domain/models/video_description.dart';
import 'package:argos/infrastructure/youtube/description_parser.dart';
import 'package:argos/infrastructure/youtube/watch_next_parser.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _fixture(String name) => jsonDecode(File('test/fixtures/$name').readAsStringSync()) as Map<String, dynamic>;

String _textOf(VideoDescription d, DescriptionSpan span) => d.text.substring(span.start, span.end);

void main() {
  group('con la respuesta real de un video con enlaces', () {
    final description = DescriptionParser.parse(_fixture('watch_next_description.json'))!;

    test('lee el texto de la descripción', () {
      expect(description.text, startsWith('The official video for “Never Gonna Give You Up” by Rick Astley.'));
    });

    test('los enlaces apuntan al destino real y no a la redirección de YouTube', () {
      final links = description.spans.where((s) => s.kind == DescriptionSpanKind.link).toList();
      expect(links, isNotEmpty);
      expect(links.first.url, 'https://linktr.ee/rickastleynever');
      expect(_textOf(description, links.first), 'https://linktr.ee/rickastleynever');
      expect(links.every((s) => !s.url!.contains('youtube.com/redirect')), isTrue);
    });

    test('las posiciones cuadran con el texto aunque haya emojis delante', () {
      final hashtag = description.spans.firstWhere((s) => s.kind == DescriptionSpanKind.hashtag);
      expect(_textOf(description, hashtag), '#RickAstleyNever');
    });

    test('lee los hashtags del título', () {
      expect(description.hashtags, ['#RickAstley', '#NeverGonnaGiveYouUp', '#OfficialMusicVideo']);
    });

    test('lee me gusta, vistas y fecha de la cabecera, con el día sobre el año', () {
      expect(description.facts.map((f) => '${f.title}|${f.caption}').toList(), [
        '19 M|Me gusta',
        '1.844.120.627|Visualizaciones',
        '24 oct|2009',
      ]);
    });

    test('lee las vistas completas y cuánto hace que se publicó', () {
      expect(description.viewsText, '1.844.120.627 visualizaciones');
      expect(description.publishedText, 'hace 17 años');
    });
  });

  group('con la respuesta real de un video con marcas de tiempo', () {
    final description = DescriptionParser.parse(_fixture('watch_next_timestamps.json'))!;
    final timestamps = description.spans.where((s) => s.kind == DescriptionSpanKind.timestamp).toList();

    test('cada marca de tiempo salta a su segundo', () {
      expect(_textOf(description, timestamps[0]), '00:00');
      expect(timestamps[0].time, Duration.zero);
      expect(_textOf(description, timestamps[1]), '00:17');
      expect(timestamps[1].time, const Duration(seconds: 17));
      expect(timestamps[2].time, const Duration(seconds: 28));
    });

    test('quita los espacios de ancho cero de los hashtags', () {
      expect(description.hashtags, ['#audiosforedits', '#editaudios', '#editaudio']);
    });

    test('la fecha va con el día arriba aunque YouTube ponga el año como valor o como etiqueta', () {
      expect(description.facts.last.title, '11 abr');
      expect(description.facts.last.caption, '2026');
    });
  });

  group('casos límite', () {
    Map<String, dynamic> response({String? text, List<Map<String, dynamic>> runs = const []}) => {
          'contents': {
            'twoColumnWatchNextResults': {
              'results': {
                'results': {
                  'contents': [
                    {
                      'videoSecondaryInfoRenderer': {
                        if (text != null) 'attributedDescription': {'content': text, 'commandRuns': runs},
                      },
                    },
                  ],
                },
              },
            },
          },
        };

    test('un video sin descripción ni cabecera da null', () {
      expect(DescriptionParser.parse(response()), isNull);
      expect(DescriptionParser.parse(response(text: '   ')), isNull);
    });

    test('las partes que quedan fuera del texto se descartan', () {
      final description = DescriptionParser.parse(response(text: 'hola', runs: [
        {
          'startIndex': 2,
          'length': 50,
          'onTap': {
            'innertubeCommand': {'urlEndpoint': {'url': 'https://a.com'}},
          },
        },
      ]))!;
      expect(description.spans, isEmpty);
    });

    test('un canal mencionado se abre por su id', () {
      final description = DescriptionParser.parse(response(text: 'con @Canal', runs: [
        {
          'startIndex': 4,
          'length': 6,
          'onTap': {
            'innertubeCommand': {'browseEndpoint': {'browseId': 'UC1234567890123456789012'}},
          },
        },
      ]))!;
      expect(description.spans.single.kind, DescriptionSpanKind.channel);
      expect(description.spans.single.channelId, 'UC1234567890123456789012');
    });

    test('una dirección que no es de redirección se deja tal cual', () {
      expect(DescriptionParser.externalUrl('https://example.com/a?q=1'), 'https://example.com/a?q=1');
      expect(
        DescriptionParser.externalUrl('https://www.youtube.com/redirect?event=x&q=https%3A%2F%2Fexample.com%2Fa'),
        'https://example.com/a',
      );
    });
  });

  test('WatchNextParser incluye la descripción en los datos del video', () {
    final details = WatchNextParser.parse(_fixture('watch_next_description.json'))!;
    expect(details.description?.facts, isNotEmpty);
    expect(details.channel.name, 'Rick Astley');
  });
}
