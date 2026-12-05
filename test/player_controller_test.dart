import 'dart:async';

import 'package:argos/domain/models/media_info.dart';
import 'package:argos/domain/models/player_state.dart';
import 'package:argos/domain/models/stream_option.dart';
import 'package:argos/domain/ports/player_engine_port.dart';
import 'package:argos/presentation/controllers/player_controller.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeEngine implements IPlayerEngine {
  final controller = StreamController<PlayerState>.broadcast();
  final loads = <({String url, int? height, Duration start})>[];
  var stops = 0;

  @override
  Stream<PlayerState> get states => controller.stream;

  @override
  Future<void> load(String url, {int? height, Duration start = Duration.zero}) async =>
      loads.add((url: url, height: height, start: start));

  @override
  Future<void> play() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> seekTo(Duration position) async {}

  @override
  Future<void> stop() async => stops++;
}

MediaInfo _info(String url) => MediaInfo(url: url, title: 't', videoOptions: const [], audioOptions: const []);

const _hd = StreamOption(label: 'HD (720p)', extension: 'mp4', height: 720);
const _fullHd = StreamOption(label: 'Full HD (1080p)', extension: 'mp4', height: 1080);

void main() {
  late _FakeEngine engine;
  late PlayerController player;

  setUp(() {
    engine = _FakeEngine();
    player = PlayerController(engine: engine);
  });

  test('un video nuevo empieza desde el principio', () async {
    await player.play(_info('https://youtu.be/a'), _hd);
    expect(engine.loads.single, (url: 'https://youtu.be/a', height: 720, start: Duration.zero));
    expect(player.quality, _hd);
  });

  test('un video nuevo puede empezar en la posición pedida', () async {
    await player.play(_info('https://youtu.be/a'), _hd, start: const Duration(minutes: 3));
    expect(engine.loads.single.start, const Duration(minutes: 3));
  });

  test('cambiar de calidad conserva la posición', () async {
    final info = _info('https://youtu.be/a');
    await player.play(info, _hd);
    engine.controller.add(const PlayerState(position: Duration(seconds: 42)));
    await Future<void>.delayed(Duration.zero);

    await player.play(info, _fullHd);
    expect(engine.loads.last, (url: 'https://youtu.be/a', height: 1080, start: const Duration(seconds: 42)));
  });

  test('pedir la misma calidad no recarga', () async {
    final info = _info('https://youtu.be/a');
    await player.play(info, _hd);
    await player.play(info, _hd);
    expect(engine.loads, hasLength(1));
  });

  test('otro video empieza de cero aunque se esté reproduciendo uno', () async {
    await player.play(_info('https://youtu.be/a'), _hd);
    engine.controller.add(const PlayerState(position: Duration(seconds: 42)));
    await Future<void>.delayed(Duration.zero);

    await player.play(_info('https://youtu.be/b'), _hd);
    expect(engine.loads.last, (url: 'https://youtu.be/b', height: 720, start: Duration.zero));
  });

  test('al cerrar el controlador se detiene la reproducción', () async {
    await player.play(_info('https://youtu.be/a'), _hd);
    player.dispose();
    expect(engine.stops, 1);
  });
}
