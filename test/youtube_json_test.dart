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
}
