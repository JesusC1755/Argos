import 'package:argos/domain/models/channel_info.dart';
import 'package:argos/domain/models/player_state.dart';
import 'package:argos/domain/models/video_details.dart';
import 'package:argos/presentation/controllers/download_controller.dart';
import 'package:argos/presentation/controllers/download_folders_controller.dart';
import 'package:argos/presentation/controllers/now_playing_controller.dart';
import 'package:argos/presentation/controllers/playback_queue_controller.dart';
import 'package:argos/presentation/controllers/player_controller.dart';
import 'package:argos/presentation/controllers/video_details_controller.dart';
import 'package:argos/presentation/controllers/watch_history_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

// Ids de 11 caracteres, como los de YouTube.
final _a = video('aaaaaaaaaaa');
final _b = video('bbbbbbbbbbb');
final _c = video('ccccccccccc');

VideoDetails _details(List related) =>
    VideoDetails(channel: const ChannelInfo(id: 'UC1', name: 'Canal'), related: List.from(related));

void main() {
  late FakePlayerEngine playerEngine;
  late FakeVideoDetailsEngine detailsEngine;
  late NowPlayingController nowPlaying;
  late PlaybackQueueController queue;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    playerEngine = FakePlayerEngine();
    detailsEngine = FakeVideoDetailsEngine()
      ..byId[_a.id] = _details([_b, _c])
      ..byId[_b.id] = _details([_a, _c])
      ..byId[_c.id] = _details([]);
    nowPlaying = NowPlayingController(
      player: PlayerController(engine: playerEngine),
      downloads: DownloadController(engine: FakeMediaEngine(), folders: DownloadFoldersController()),
      history: WatchHistoryController(store: FakeWatchHistoryStore()),
    );
    final details = VideoDetailsController(engine: detailsEngine, nowPlaying: nowPlaying);
    queue = PlaybackQueueController(nowPlaying: nowPlaying, videoDetails: details);
  });

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  Future<void> endVideo() async {
    playerEngine.controller.add(const PlayerState(isEnded: true));
    await settle();
  }

  test('sin video no hay anterior ni siguiente', () {
    expect(queue.canGoPrevious, isFalse);
    expect(queue.canGoNext, isFalse);
  });

  test('el siguiente es el primer recomendado', () async {
    await nowPlaying.open(_a);
    await settle();
    expect(queue.nextVideo, _b);
    expect(queue.canGoNext, isTrue);
  });

  test('el siguiente se salta los videos ya vistos', () async {
    await nowPlaying.open(_a);
    await nowPlaying.open(_b);
    await settle();
    // Los recomendados de B son A (visto) y C.
    expect(queue.nextVideo, _c);
  });

  test('sin recomendados no hay siguiente', () async {
    await nowPlaying.open(_c);
    await settle();
    expect(queue.canGoNext, isFalse);
  });

  test('next abre el siguiente y previous vuelve al anterior', () async {
    await nowPlaying.open(_a);
    await settle();
    await queue.next();
    expect(nowPlaying.video, _b);
    expect(queue.canGoPrevious, isTrue);

    await queue.previous();
    expect(nowPlaying.video, _a);
    expect(queue.canGoPrevious, isFalse);
  });

  test('avisa cuando llegan los recomendados, para que el botón se active', () async {
    final canGoNext = <bool>[];
    queue.addListener(() => canGoNext.add(queue.canGoNext));
    await nowPlaying.open(_a);
    await settle();
    expect(canGoNext.first, isFalse);
    expect(canGoNext.last, isTrue);
  });

  group('autoplay', () {
    test('está activado por defecto y se guarda', () async {
      await queue.load();
      expect(queue.autoplay, isTrue);
      await queue.setAutoplay(false);

      final other = PlaybackQueueController(
        nowPlaying: nowPlaying,
        videoDetails: VideoDetailsController(engine: detailsEngine, nowPlaying: nowPlaying),
      );
      await other.load();
      expect(other.autoplay, isFalse);
    });

    test('al terminar el video pasa solo al siguiente', () async {
      await nowPlaying.open(_a);
      await settle();
      await endVideo();
      expect(nowPlaying.video, _b);
    });

    test('desactivado, el video se queda donde terminó', () async {
      await queue.setAutoplay(false);
      await nowPlaying.open(_a);
      await settle();
      await endVideo();
      expect(nowPlaying.video, _a);
    });

    test('sin siguiente no hace nada', () async {
      await nowPlaying.open(_c);
      await settle();
      await endVideo();
      expect(nowPlaying.video, _c);
    });
  });
}
