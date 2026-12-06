import 'package:argos/presentation/controllers/download_controller.dart';
import 'package:argos/presentation/controllers/download_folders_controller.dart';
import 'package:argos/presentation/controllers/fullscreen_controller.dart';
import 'package:argos/presentation/controllers/now_playing_controller.dart';
import 'package:argos/presentation/controllers/player_controller.dart';
import 'package:argos/presentation/controllers/watch_history_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

final _a = video('aaaaaaaaaaa');

void main() {
  late FakeScreenMode screenMode;
  late NowPlayingController nowPlaying;
  late FullscreenController fullscreen;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    screenMode = FakeScreenMode();
    nowPlaying = NowPlayingController(
      player: PlayerController(engine: FakePlayerEngine()),
      downloads: DownloadController(engine: FakeMediaEngine(), folders: DownloadFoldersController()),
      history: WatchHistoryController(store: FakeWatchHistoryStore()),
    );
    fullscreen = FullscreenController(screenMode: screenMode, nowPlaying: nowPlaying);
    await nowPlaying.open(_a);
  });

  test('no se puede entrar con el video en la tarjeta', () {
    fullscreen.enter();
    expect(fullscreen.isFullscreen, isFalse);
    expect(screenMode.calls, isEmpty);
  });

  test('con el video en grande entra y sale, y avisa a la pantalla', () {
    nowPlaying.setExpanded(true);
    fullscreen.enter();
    expect(fullscreen.isFullscreen, isTrue);
    fullscreen.exit();
    expect(fullscreen.isFullscreen, isFalse);
    expect(screenMode.calls, [true, false]);
  });

  test('toggle alterna', () {
    nowPlaying.setExpanded(true);
    fullscreen.toggle();
    expect(fullscreen.isFullscreen, isTrue);
    fullscreen.toggle();
    expect(fullscreen.isFullscreen, isFalse);
  });

  test('al recoger el video a la tarjeta sale de la pantalla completa', () {
    nowPlaying.setExpanded(true);
    fullscreen.enter();
    nowPlaying.setExpanded(false);
    expect(fullscreen.isFullscreen, isFalse);
    expect(screenMode.calls, [true, false]);
  });

  test('al cerrar el video sale de la pantalla completa', () async {
    nowPlaying.setExpanded(true);
    fullscreen.enter();
    await nowPlaying.close();
    expect(fullscreen.isFullscreen, isFalse);
  });

  test('reset deja la app en vertical', () async {
    await fullscreen.reset();
    expect(screenMode.calls, [false]);
  });
}
