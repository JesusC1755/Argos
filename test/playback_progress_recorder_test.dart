import 'dart:async';

import 'package:argos/domain/models/player_state.dart';
import 'package:argos/domain/ports/player_engine_port.dart';
import 'package:argos/presentation/controllers/playback_progress_recorder.dart';
import 'package:argos/presentation/controllers/player_controller.dart';
import 'package:argos/presentation/controllers/watch_history_controller.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

class _Engine implements IPlayerEngine {
  final controller = StreamController<PlayerState>.broadcast(sync: true);

  @override
  Stream<PlayerState> get states => controller.stream;

  @override
  Future<void> load(String url, {int? height, Duration start = Duration.zero}) async {}

  @override
  Future<void> play() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> seekTo(Duration position) async {}

  @override
  Future<void> stop() async {}
}

void main() {
  late _Engine engine;
  late PlayerController player;
  late FakeWatchHistoryStore store;
  late WatchHistoryController history;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    engine = _Engine();
    player = PlayerController(engine: engine);
    store = FakeWatchHistoryStore();
    history = WatchHistoryController(store: store);
  });

  PlaybackProgressRecorder recorder() => PlaybackProgressRecorder(player: player, history: history, video: video('a'));

  Duration? saved() => store.entries['a']?.position;

  test('guarda la posición al pausar', () {
    final r = recorder();
    engine.controller.add(const PlayerState(isPlaying: true, position: Duration(seconds: 20)));
    expect(saved(), isNull);
    engine.controller.add(const PlayerState(isPlaying: false, position: Duration(seconds: 25)));
    expect(saved(), const Duration(seconds: 25));
    r.dispose();
  });

  test('guarda cada 15 s mientras suena, y no mientras está en pausa', () {
    fakeAsync((async) {
      final r = recorder();
      engine.controller.add(const PlayerState(isPlaying: true, position: Duration(seconds: 5)));
      async.elapse(PlaybackProgressRecorder.interval);
      expect(saved(), const Duration(seconds: 5));

      engine.controller.add(const PlayerState(isPlaying: false, position: Duration(seconds: 8)));
      store.entries.clear();
      async.elapse(PlaybackProgressRecorder.interval * 2);
      expect(saved(), isNull);
      r.dispose();
    });
  });

  test('al cerrar guarda la posición, y no guarda si nunca avanzó', () async {
    var r = recorder();
    r.dispose();
    await Future<void>.delayed(Duration.zero);
    expect(saved(), isNull);

    r = recorder();
    engine.controller.add(const PlayerState(isPlaying: true, position: Duration(seconds: 90)));
    r.dispose();
    await Future<void>.delayed(Duration.zero);
    expect(saved(), const Duration(seconds: 90));
  });
}
