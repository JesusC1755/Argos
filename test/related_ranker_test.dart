import 'package:argos/core/utils/related_ranker.dart';
import 'package:argos/domain/models/video_summary.dart';
import 'package:flutter_test/flutter_test.dart';

VideoSummary _v(String id, {String title = 'titulo', String channel = 'canal', String? channelId}) =>
    VideoSummary(id: id, title: title, channel: channel, channelId: channelId, duration: const Duration(minutes: 3));

List<String> _ids(List<VideoSummary> videos) => videos.map((v) => v.id).toList();

void main() {
  final videos = [_v('a', channelId: 'UC1'), _v('b', channelId: 'UC2'), _v('c', channelId: 'UC3'), _v('d')];

  test('sin señales conserva el orden de YouTube', () {
    expect(_ids(RelatedRanker().rank(videos)), ['a', 'b', 'c', 'd']);
  });

  test('sube los videos de canales suscritos', () {
    final ranked = RelatedRanker(subscribedChannels: {'UC3'}).rank(videos);
    expect(_ids(ranked), ['c', 'a', 'b', 'd']);
  });

  test('sube los canales que más se han visto, hasta un tope', () {
    final ranked = RelatedRanker(watchedPerChannel: {'UC2': 1, 'UC3': 50}).rank(videos);
    expect(_ids(ranked), ['c', 'b', 'a', 'd']);
  });

  test('estar suscrito pesa más que haber visto un canal', () {
    final ranked = RelatedRanker(subscribedChannels: {'UC1'}, watchedPerChannel: {'UC2': 50}).rank(videos);
    expect(_ids(ranked), ['a', 'b', 'c', 'd']);
  });

  test('sube lo que casa con una búsqueda reciente, sin tildes ni mayúsculas', () {
    final list = [_v('a'), _v('b', title: 'Canción de Shakira en vivo'), _v('c', channel: 'Shakira')];
    expect(_ids(RelatedRanker(searches: ['cancion shakira']).rank(list)), ['b', 'a', 'c']);
  });

  test('la búsqueda debe casar entera: una sola palabra no basta', () {
    final list = [_v('a'), _v('b', title: 'Shakira')];
    expect(_ids(RelatedRanker(searches: ['shakira dai dai']).rank(list)), ['a', 'b']);
  });

  test('los videos ya vistos van al final aunque su canal sea suscrito', () {
    final ranked = RelatedRanker(subscribedChannels: {'UC1'}, seen: {'a', 'b'}).rank(videos);
    expect(_ids(ranked), ['c', 'd', 'a', 'b']);
  });

  test('no pierde ni repite videos', () {
    final ranked = RelatedRanker(subscribedChannels: {'UC2'}, seen: {'d'}, searches: ['x']).rank(videos);
    expect(_ids(ranked)..sort(), ['a', 'b', 'c', 'd']);
  });
}
