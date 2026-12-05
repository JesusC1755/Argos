import 'package:argos/domain/models/media_info.dart';
import 'package:argos/domain/models/player_state.dart';
import 'package:argos/presentation/controllers/player_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

MediaInfo _info(String url) => MediaInfo(url: url, title: 't', videoOptions: const [], audioOptions: const []);

void main() {
  late FakePlayerEngine engine;
  late PlayerController player;

  setUp(() {
    engine = FakePlayerEngine();
    player = PlayerController(engine: engine);
  });

  test('un video nuevo empieza desde el principio', () async {
    await player.play(_info('https://youtu.be/a'), hd);
    expect(engine.loads.single, (url: 'https://youtu.be/a', height: 720, start: Duration.zero));
    expect(player.quality, hd);
  });

  test('un video nuevo puede empezar en la posición pedida', () async {
    await player.play(_info('https://youtu.be/a'), hd, start: const Duration(minutes: 3));
    expect(engine.loads.single.start, const Duration(minutes: 3));
  });

  test('cambiar de calidad conserva la posición', () async {
    final info = _info('https://youtu.be/a');
    await player.play(info, hd);
    engine.controller.add(const PlayerState(position: Duration(seconds: 42)));
    await Future<void>.delayed(Duration.zero);

    await player.play(info, fullHd);
    expect(engine.loads.last, (url: 'https://youtu.be/a', height: 1080, start: const Duration(seconds: 42)));
  });

  test('pedir la misma calidad no recarga', () async {
    final info = _info('https://youtu.be/a');
    await player.play(info, hd);
    await player.play(info, hd);
    expect(engine.loads, hasLength(1));
  });

  test('otro video empieza de cero aunque se esté reproduciendo uno', () async {
    await player.play(_info('https://youtu.be/a'), hd);
    engine.controller.add(const PlayerState(position: Duration(seconds: 42)));
    await Future<void>.delayed(Duration.zero);

    await player.play(_info('https://youtu.be/b'), hd);
    expect(engine.loads.last, (url: 'https://youtu.be/b', height: 720, start: Duration.zero));
  });

  test('pasa el título, el canal y la miniatura al motor', () async {
    await player.play(mediaInfo('https://youtu.be/a', title: 'Mi video'), hd);
    expect(engine.metadata.single, (title: 'Mi video', artist: 'canal', thumbnailUrl: 'https://i.ytimg.com/x.jpg'));
  });

  test('stop detiene el motor y olvida el video', () async {
    await player.play(_info('https://youtu.be/a'), hd);
    await player.stop();
    expect(engine.stops, 1);
    expect(player.hasVideo, isFalse);
    expect(player.quality, isNull);
  });

  test('al cerrar el controlador se detiene la reproducción', () async {
    await player.play(_info('https://youtu.be/a'), hd);
    player.dispose();
    expect(engine.stops, 1);
  });
}
