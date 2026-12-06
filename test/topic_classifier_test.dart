import 'package:argos/core/utils/topic_classifier.dart';
import 'package:argos/domain/models/video_summary.dart';
import 'package:argos/domain/models/video_topic.dart';
import 'package:flutter_test/flutter_test.dart';

Set<VideoTopic> _topics(String title, {String channel = 'Canal', int minutes = 4}) => TopicClassifier.of(
      VideoSummary(id: 'x', title: title, channel: channel, duration: Duration(minutes: minutes)),
    );

void main() {
  test('un videoclip es música', () {
    expect(_topics('Juanes - La Camisa Negra (Video Oficial)'), {VideoTopic.music});
    expect(_topics('Ryan Castro, Feid - Mi Cama (Official Video)'), {VideoTopic.music});
  });

  test('los canales de música se reconocen aunque el título no diga nada', () {
    expect(_topics('La Camisa Negra', channel: 'JuanesVEVO'), contains(VideoTopic.music));
    expect(_topics('Bailando', channel: 'Enrique Iglesias - Topic'), contains(VideoTopic.music));
  });

  test('«Official HD Video» y variantes también son música', () {
    expect(_topics('Survivor - Eye Of The Tiger (Official HD Video)'), contains(VideoTopic.music));
    expect(_topics('Whitney Houston - I Wanna Dance (Official 4K Video)'), contains(VideoTopic.music));
    expect(_topics('Artista - Canto (Audio Oficial)'), contains(VideoTopic.music));
  });

  test('«Official» solo, sin ser video musical, no es música', () {
    expect(_topics('Tráiler oficial de la película').contains(VideoTopic.music), isFalse);
    expect(_topics('Anuncio official del evento').contains(VideoTopic.music), isFalse);
  });

  test('un mix también es música', () {
    expect(_topics('Megamix 2025'), containsAll([VideoTopic.mixes, VideoTopic.music]));
  });

  test('un mix se reconoce por su título, o por ser música muy larga', () {
    expect(_topics('Mix Reggaeton 2025 - Lo mejor'), containsAll([VideoTopic.music, VideoTopic.mixes]));
    expect(_topics('Sesión de salsa para bailar', minutes: 90), containsAll([VideoTopic.music, VideoTopic.mixes]));
    expect(_topics('Salsa clásica', minutes: 20).contains(VideoTopic.mixes), isFalse);
  });

  test('videojuegos, podcasts y demás temas', () {
    expect(_topics('Minecraft: sobreviviendo 100 días | Gameplay'), contains(VideoTopic.gaming));
    expect(_topics('Episodio 45 - Podcast de historia'), contains(VideoTopic.podcasts));
    expect(_topics('Noticias de última hora'), contains(VideoTopic.news));
    expect(_topics('Resumen del partido de fútbol'), contains(VideoTopic.sports));
    expect(_topics('Receta de arroz con pollo'), contains(VideoTopic.cooking));
    expect(_topics('Review del iPhone 16'), contains(VideoTopic.tech));
    expect(_topics('Tráiler oficial de la película'), contains(VideoTopic.movies));
  });

  test('ignora tildes y mayúsculas', () {
    expect(_topics('CANCIÓN DE AMOR'), contains(VideoTopic.music));
  });

  test('no confunde palabras que solo contienen una clave', () {
    expect(_topics('Popularidad de los popes'), isEmpty);
    expect(_topics('Mixtura de colores y sabores').contains(VideoTopic.mixes), isFalse);
  });

  test('lo que no encaja en ningún tema da vacío', () {
    expect(_topics('Mi viaje a la montaña'), isEmpty);
  });
}
