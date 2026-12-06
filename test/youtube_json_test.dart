import 'package:argos/infrastructure/youtube/youtube_json.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parseDuration: minutos, horas y formatos inválidos', () {
    expect(YouTubeJson.parseDuration('0:45'), const Duration(seconds: 45));
    expect(YouTubeJson.parseDuration('1:02:03'), const Duration(hours: 1, minutes: 2, seconds: 3));
    expect(YouTubeJson.parseDuration('EN VIVO'), isNull);
    expect(YouTubeJson.parseDuration(null), isNull);
  });

  test('at recorre mapas y listas y devuelve null si algo falta', () {
    final json = {
      'a': [
        {'b': 'x'}
      ]
    };
    expect(YouTubeJson.at(json, ['a', 0, 'b']), 'x');
    expect(YouTubeJson.at(json, ['a', 1, 'b']), isNull);
    expect(YouTubeJson.at(json, ['z', 'b']), isNull);
    expect(YouTubeJson.at(null, ['a']), isNull);
  });

  test('text une las runs o toma simpleText', () {
    expect(YouTubeJson.text({'simpleText': 'hola'}), 'hola');
    expect(YouTubeJson.text({'runs': [{'text': 'a'}, {'text': 'b'}]}), 'ab');
    expect(YouTubeJson.text('x'), isNull);
  });

  test('plain cambia los espacios de no separación y recorta', () {
    expect(YouTubeJson.plain('74\u00a0K'), '74 K');
    expect(YouTubeJson.plain(' 4,5\u202fM '), '4,5 M');
  });

  test('plainText lee el campo con plain aplicado, o null si no es texto', () {
    expect(YouTubeJson.plainText({'simpleText': '2,4\u00a0M'}), '2,4 M');
    expect(
        YouTubeJson.plainText({
          'runs': [
            {'text': '19\u00a0M'}
          ]
        }),
        '19 M');
    expect(YouTubeJson.plainText(null), isNull);
  });
}
