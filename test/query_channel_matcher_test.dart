import 'package:argos/core/utils/query_channel_matcher.dart';
import 'package:argos/domain/models/video_summary.dart';
import 'package:flutter_test/flutter_test.dart';

VideoSummary _by(String channel, {String? channelId = 'UC1', String id = 'v'}) =>
    VideoSummary(id: id, title: 't', channel: channel, channelId: channelId, duration: const Duration(minutes: 3));

void main() {
  test('el nombre del canal dentro de la búsqueda lo identifica aunque haya más palabras', () {
    final match = QueryChannelMatcher.find('Shakira dai dai', [_by('Otro', id: 'a'), _by('Shakira', id: 'b')]);
    expect(match?.id, 'b');
  });

  test('no distingue mayúsculas, tildes ni signos', () {
    expect(QueryChannelMatcher.find('beyonce halo', [_by('Beyoncé')]), isNotNull);
    expect(QueryChannelMatcher.find('el cantante del ghetto', [_by('El Cantante Del Ghetto')]), isNotNull);
    expect(QueryChannelMatcher.find('luis fonsi despacito', [_by('LUIS-FONSI!')]), isNotNull);
  });

  test('un nombre de varias palabras exige todas', () {
    expect(QueryChannelMatcher.find('ryan hopi sende', [_by('Ryan Castro')]), isNull);
    expect(QueryChannelMatcher.find('castro ryan hopi sende', [_by('Ryan Castro')]), isNotNull);
  });

  test('un canal con otro nombre parecido no casa: ShakiraVEVO no es Shakira', () {
    expect(QueryChannelMatcher.find('shakira dai dai', [_by('ShakiraVEVO')]), isNull);
    expect(QueryChannelMatcher.find('shakira dai dai', [_by('Shakira - Topic')]), isNull);
  });

  test('gana el primer resultado que casa, en el orden de YouTube', () {
    final match = QueryChannelMatcher.find('shakira burna boy dai dai', [
      _by('Burna Boy', id: 'a', channelId: 'UC2'),
      _by('Shakira', id: 'b', channelId: 'UC1'),
    ]);
    expect(match?.channelId, 'UC2');
  });

  test('un resultado sin id de canal se salta', () {
    final match = QueryChannelMatcher.find('shakira', [_by('Shakira', channelId: null, id: 'a'), _by('Shakira', id: 'b')]);
    expect(match?.id, 'b');
  });

  test('un nombre demasiado corto no cuenta como nombre de canal', () {
    expect(QueryChannelMatcher.find('q musica', [_by('Q')]), isNull);
    expect(QueryChannelMatcher.find('u2 one', [_by('U2')]), isNull);
    expect(QueryChannelMatcher.find('bts dynamite', [_by('BTS')]), isNotNull);
  });

  test('solo se miran los primeros resultados', () {
    final results = [for (var i = 0; i < 10; i++) _by('Otro $i', id: 'o$i'), _by('Shakira', id: 'tarde')];
    expect(QueryChannelMatcher.find('shakira dai dai', results), isNull);
  });

  test('búsqueda vacía o sin resultados no casa con nada', () {
    expect(QueryChannelMatcher.find('', [_by('Shakira')]), isNull);
    expect(QueryChannelMatcher.find('shakira', const []), isNull);
  });

  test('words quita tildes, signos y mayúsculas', () {
    expect(QueryChannelMatcher.words('Beyoncé - Topic'), ['beyonce', 'topic']);
    expect(QueryChannelMatcher.words('  ¡Año Nuevo!  '), ['ano', 'nuevo']);
  });
}
