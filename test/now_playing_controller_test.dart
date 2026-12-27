import 'dart:async';

import 'package:argos/domain/models/media_info.dart';
import 'package:argos/domain/models/player_state.dart';
import 'package:argos/presentation/controllers/download_controller.dart';
import 'package:argos/presentation/controllers/download_folders_controller.dart';
import 'package:argos/presentation/controllers/now_playing_controller.dart';
import 'package:argos/presentation/controllers/player_controller.dart';
import 'package:argos/presentation/controllers/watch_history_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

// Ids de 11 caracteres, como los de YouTube.
final _a = video('aaaaaaaaaaa');
final _b = video('bbbbbbbbbbb');
final _c = video('ccccccccccc');

void main() {
  late FakePlayerEngine playerEngine;
  late FakeMediaEngine mediaEngine;
  late FakeWatchHistoryStore store;
  late WatchHistoryController history;
  late NowPlayingController nowPlaying;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    playerEngine = FakePlayerEngine();
    mediaEngine = FakeMediaEngine();
    store = FakeWatchHistoryStore();
    history = WatchHistoryController(store: store);
    nowPlaying = NowPlayingController(
      player: PlayerController(engine: playerEngine),
      downloads: DownloadController(engine: mediaEngine, folders: DownloadFoldersController()),
      history: history,
    );
  });

  test('abre un video: lo analiza, lo reproduce en la mejor calidad y lo anota en el historial', () async {
    await nowPlaying.open(_a);
    expect(nowPlaying.video, _a);
    expect(mediaEngine.analyzed, [_a.url]);
    expect(playerEngine.loads.single, (url: _a.url, height: 1080, start: Duration.zero));
    expect(history.entries.map((e) => e.video.id), [_a.id]);
  });

  test('abrir el mismo video otra vez no lo reinicia', () async {
    await nowPlaying.open(_a);
    await nowPlaying.open(_a);
    expect(mediaEngine.analyzed, hasLength(1));
    expect(playerEngine.loads, hasLength(1));
  });

  group('volver al video anterior', () {
    test('sin nada visto antes no hay a dónde volver', () async {
      expect(nowPlaying.canGoPrevious, isFalse);
      await nowPlaying.open(_a);
      expect(nowPlaying.canGoPrevious, isFalse);
      await nowPlaying.openPrevious();
      expect(nowPlaying.video, _a);
    });

    test('vuelve de uno en uno, en orden inverso', () async {
      await nowPlaying.open(_a);
      await nowPlaying.open(_b);
      await nowPlaying.open(_c);
      expect(nowPlaying.canGoPrevious, isTrue);

      await nowPlaying.openPrevious();
      expect(nowPlaying.video, _b);
      await nowPlaying.openPrevious();
      expect(nowPlaying.video, _a);
      expect(nowPlaying.canGoPrevious, isFalse);
    });

    test('volver no apila el video que se deja: no se puede ir y venir', () async {
      await nowPlaying.open(_a);
      await nowPlaying.open(_b);
      await nowPlaying.openPrevious();
      expect(nowPlaying.canGoPrevious, isFalse);
    });

    test('recuerda cuáles se vieron, incluido el actual', () async {
      await nowPlaying.open(_a);
      await nowPlaying.open(_b);
      expect(nowPlaying.hasSeen(_a.id), isTrue);
      expect(nowPlaying.hasSeen(_b.id), isTrue);
      expect(nowPlaying.hasSeen(_c.id), isFalse);
    });

    test('cerrar el video borra lo visto', () async {
      await nowPlaying.open(_a);
      await nowPlaying.open(_b);
      await nowPlaying.close();
      expect(nowPlaying.canGoPrevious, isFalse);
      expect(nowPlaying.hasSeen(_a.id), isFalse);
    });
  });

  test('otro video reemplaza al anterior y detiene el que sonaba', () async {
    await nowPlaying.open(_a);
    await nowPlaying.open(_b);
    expect(nowPlaying.video, _b);
    expect(playerEngine.stops, 1);
    expect(playerEngine.loads.map((l) => l.url), [_a.url, _b.url]);
  });

  test('reanuda desde donde se dejó', () async {
    await history.savePosition(_a, const Duration(minutes: 5));
    await nowPlaying.open(_a);
    expect(playerEngine.loads.single.start, const Duration(minutes: 5));
  });

  test('si se abre otro mientras uno se analiza, el primero se descarta', () async {
    final slow = Completer<MediaInfo>();
    mediaEngine.gates[_a.url] = slow;

    final first = nowPlaying.open(_a);
    await nowPlaying.open(_b);
    slow.complete(mediaInfo(_a.url));
    await first;

    expect(nowPlaying.video, _b);
    expect(playerEngine.loads.map((l) => l.url), [_b.url]);
  });

  test('cerrar detiene el video, lo quita y guarda la posición', () async {
    await nowPlaying.open(_a);
    playerEngine.controller.add(const PlayerState(isPlaying: true, position: Duration(minutes: 3)));
    await nowPlaying.close();
    await Future<void>.delayed(Duration.zero);

    expect(nowPlaying.video, isNull);
    expect(playerEngine.stops, 1);
    expect(store.entries[_a.id]?.position, const Duration(minutes: 3));
  });

  test('retry vuelve a analizar el video actual', () async {
    await nowPlaying.open(_a);
    await nowPlaying.retry();
    expect(mediaEngine.analyzed, [_a.url, _a.url]);
  });

  test('reintentar mientras llegan las pistas conserva la solicitud en curso', () async {
    final analysis = Completer<MediaInfo>();
    mediaEngine.gates[_a.url] = analysis;
    final opening = nowPlaying.open(_a);
    await nowPlaying.retry();
    expect(mediaEngine.analyzed, [_a.url]);

    analysis.complete(mediaInfo(_a.url));
    await opening;
    expect(playerEngine.loads, hasLength(1));
  });

  test('ampliar el video avisa solo si cambia y mantiene la pantalla encendida', () async {
    await nowPlaying.open(_a);
    var notified = 0;
    nowPlaying.addListener(() => notified++);

    nowPlaying.setExpanded(true);
    nowPlaying.setExpanded(true);
    expect(nowPlaying.isExpanded, isTrue);
    nowPlaying.setExpanded(false);

    expect(nowPlaying.isExpanded, isFalse);
    expect(notified, 2);
    expect(playerEngine.keepScreenOnCalls, [true, false]);
  });

  test('sin video no hay nada que ampliar', () {
    nowPlaying.setExpanded(true);
    expect(nowPlaying.isExpanded, isFalse);
  });

  test('cerrar el video lo devuelve a la tarjeta y libera la pantalla', () async {
    await nowPlaying.open(_a);
    nowPlaying.setExpanded(true);
    await nowPlaying.close();

    expect(nowPlaying.isExpanded, isFalse);
    expect(playerEngine.keepScreenOnCalls.last, isFalse);
  });
}
