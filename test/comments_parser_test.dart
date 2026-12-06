import 'dart:convert';
import 'dart:io';

import 'package:argos/infrastructure/youtube/comments_parser.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _fixture(String name) =>
    jsonDecode(File('test/fixtures/$name').readAsStringSync())
        as Map<String, dynamic>;

void main() {
  group('primera página', () {
    test(
        'lee los comentarios en el orden del hilo, con autor, texto, tiempo y me gusta',
        () {
      final page = CommentsParser.parse(_fixture('comments_first.json'));
      expect(page.comments, hasLength(3));
      final first = page.comments.first;
      expect(first.id, 'UgwPwTibxdgqCHZxktd4AaABAg');
      expect(first.author, '@bdr8823');
      expect(first.text,
          'My algebra teacher said that this was a link to the test answers');
      expect(first.publishedText, 'hace 7 años');
      expect(first.likesText, '74 K');
      expect(first.replyCountText, '746');
      expect(first.isCreator, isFalse);
      expect(first.avatarUrl, startsWith('https://yt3.ggpht.com/'));
    });

    test('trae el total de comentarios y el token de la página siguiente', () {
      final page = CommentsParser.parse(_fixture('comments_first.json'));
      expect(page.countText, '2.463.137 comentarios');
      expect(page.nextToken, 'TOKEN_COMENTARIOS_2');
    });

    test('un hilo cuya entidad no llegó se descarta', () {
      final json = _fixture('comments_first.json');
      final mutations =
          json['frameworkUpdates']['entityBatchUpdate']['mutations'] as List;
      mutations.removeAt(0);
      expect(CommentsParser.parse(json).comments, hasLength(2));
    });

    test('un comentario sin me gusta ni respuestas deja esos datos vacíos', () {
      final json = _fixture('comments_first.json');
      final toolbar = json['frameworkUpdates']['entityBatchUpdate']['mutations']
          [0]['payload']['commentEntityPayload']['toolbar'] as Map;
      toolbar['likeCountNotliked'] = '';
      toolbar['replyCount'] = '0';
      final first = CommentsParser.parse(json).comments.first;
      expect(first.likesText, isNull);
      expect(first.replyCountText, isNull);
    });
  });

  group('páginas siguientes', () {
    test('se leen igual, sin total, y con el token de la que sigue', () {
      final page = CommentsParser.parse(_fixture('comments_more.json'));
      expect(page.comments, hasLength(3));
      expect(page.countText, isNull);
      expect(page.nextToken, 'TOKEN_COMENTARIOS_3');
    });

    test('la última página no trae token', () {
      final json = _fixture('comments_more.json');
      final items = json['onResponseReceivedEndpoints'][0]
          ['appendContinuationItemsAction']['continuationItems'] as List;
      items.removeLast();
      expect(CommentsParser.parse(json).nextToken, isNull);
    });

    test('el token de las respuestas de un hilo no se toma por el de la lista',
        () {
      final json = _fixture('comments_more.json');
      final items = json['onResponseReceivedEndpoints'][0]
          ['appendContinuationItemsAction']['continuationItems'] as List;
      items.removeLast();
      items.first['commentThreadRenderer']['replies'] = {
        'commentRepliesRenderer': {
          'contents': [
            {
              'continuationItemRenderer': {
                'continuationEndpoint': {
                  'continuationCommand': {'token': 'TOKEN_RESPUESTAS'},
                },
              },
            },
          ],
        },
      };
      expect(CommentsParser.parse(json).nextToken, isNull);
    });
  });

  test('una respuesta vacía da una página vacía', () {
    final page = CommentsParser.parse({});
    expect(page.comments, isEmpty);
    expect(page.nextToken, isNull);
    expect(page.countText, isNull);
  });
}
