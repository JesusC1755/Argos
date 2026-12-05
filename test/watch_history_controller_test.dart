import 'package:argos/presentation/controllers/watch_history_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

void main() {
  late FakeWatchHistoryStore store;
  late WatchHistoryController history;
  var clock = DateTime(2026, 12, 1);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    store = FakeWatchHistoryStore();
    clock = DateTime(2026, 12, 1);
    history = WatchHistoryController(store: store, now: () => clock = clock.add(const Duration(seconds: 1)));
  });

  test('guarda lo visto con el más reciente primero y lo recupera al cargar', () async {
    await history.record(video('a'));
    await history.record(video('b'));
    await history.record(video('a'));
    expect(history.entries.map((e) => e.video.id), ['a', 'b']);

    final reloaded = WatchHistoryController(store: store);
    await reloaded.load();
    expect(reloaded.entries.map((e) => e.video.id), ['a', 'b']);
  });

  test('abrir de nuevo un video conserva la posición guardada', () async {
    await history.savePosition(video('a'), const Duration(minutes: 4));
    await history.record(video('a'));
    expect(history.entries.single.position, const Duration(minutes: 4));
  });

  test('solo se reanuda si se vio más de 10 s y quedan más de 15 s', () async {
    await history.savePosition(video('poco', minutes: 10), const Duration(seconds: 5));
    await history.savePosition(video('mitad', minutes: 10), const Duration(minutes: 5));
    await history.savePosition(video('casi', minutes: 10), const Duration(minutes: 9, seconds: 50));
    expect(history.resumeAt('poco'), isNull);
    expect(history.resumeAt('mitad'), const Duration(minutes: 5));
    expect(history.resumeAt('casi'), isNull);
    expect(history.resumeAt('desconocido'), isNull);
    expect(history.progressOf('mitad'), 0.5);
    expect(history.progressOf('desconocido'), isNull);
  });

  test('pausado no guarda nada, y la pausa se recuerda', () async {
    await history.setPaused(true);
    await history.record(video('a'));
    expect(history.entries, isEmpty);
    expect(store.entries, isEmpty);

    final reloaded = WatchHistoryController(store: store);
    await reloaded.load();
    expect(reloaded.paused, isTrue);
  });

  test('conserva como mucho 500 entradas y borra las más antiguas', () async {
    for (var i = 0; i < WatchHistoryController.maxEntries + 3; i++) {
      await history.record(video('v$i'));
    }
    expect(history.entries, hasLength(WatchHistoryController.maxEntries));
    expect(history.entries.first.video.id, 'v502');
    expect(store.entries, hasLength(WatchHistoryController.maxEntries));
    expect(store.entries.containsKey('v0'), isFalse);
  });

  test('quitar uno y borrar todo', () async {
    await history.record(video('a'));
    await history.record(video('b'));
    await history.remove('a');
    expect(history.entries.map((e) => e.video.id), ['b']);
    await history.clear();
    expect(history.entries, isEmpty);
    expect(store.entries, isEmpty);
  });
}
