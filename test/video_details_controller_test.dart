import 'dart:async';

import 'package:argos/domain/models/channel_info.dart';
import 'package:argos/domain/models/video_details.dart';
import 'package:argos/presentation/controllers/download_controller.dart';
import 'package:argos/presentation/controllers/download_folders_controller.dart';
import 'package:argos/presentation/controllers/now_playing_controller.dart';
import 'package:argos/presentation/controllers/player_controller.dart';
import 'package:argos/presentation/controllers/video_details_controller.dart';
import 'package:argos/presentation/controllers/watch_history_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

// Ids de 11 caracteres, como los de YouTube.
final _a = video('aaaaaaaaaaa');
final _b = video('bbbbbbbbbbb');

VideoDetails _details(String channel) => VideoDetails(channel: ChannelInfo(id: 'UC$channel', name: channel));

void main() {
  late FakeVideoDetailsEngine engine;
  late NowPlayingController nowPlaying;
  late VideoDetailsController details;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    engine = FakeVideoDetailsEngine()
      ..byId[_a.id] = _details('A')
      ..byId[_b.id] = _details('B');
    nowPlaying = NowPlayingController(
      player: PlayerController(engine: FakePlayerEngine()),
      downloads: DownloadController(engine: FakeMediaEngine(), folders: DownloadFoldersController()),
      history: WatchHistoryController(store: FakeWatchHistoryStore()),
    );
    details = VideoDetailsController(engine: engine, nowPlaying: nowPlaying);
  });

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('pide los datos al abrir un video', () async {
    await nowPlaying.open(_a);
    await settle();
    expect(details.details?.channel.name, 'A');
    expect(engine.requested, [_a.id]);
  });

  test('volver a un video ya visto no repite la petición', () async {
    await nowPlaying.open(_a);
    await settle();
    await nowPlaying.open(_b);
    await settle();
    await nowPlaying.open(_a);
    await settle();
    expect(details.details?.channel.name, 'A');
    expect(engine.requested, [_a.id, _b.id]);
  });

  test('la respuesta tardía de un video anterior no pisa a la del actual', () async {
    engine.gates[_a.id] = Completer<VideoDetails>();
    await nowPlaying.open(_a);
    await nowPlaying.open(_b);
    await settle();
    engine.gates[_a.id]!.complete(_details('A'));
    await settle();
    expect(details.details?.channel.name, 'B');
  });

  test('si falla no hay datos y el video sigue', () async {
    engine.byId.remove(_a.id);
    await nowPlaying.open(_a);
    await settle();
    expect(details.details, isNull);
    expect(nowPlaying.video, _a);
  });

  test('al cerrar el video no quedan datos', () async {
    await nowPlaying.open(_a);
    await settle();
    await nowPlaying.close();
    expect(details.details, isNull);
  });
}
