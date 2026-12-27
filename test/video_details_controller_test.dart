import 'dart:async';

import 'package:argos/domain/models/channel_info.dart';
import 'package:argos/domain/models/media_info.dart';
import 'package:argos/domain/models/video_details.dart';
import 'package:argos/domain/ports/media_engine_port.dart';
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
  late FakeMediaEngine mediaEngine;
  late NowPlayingController nowPlaying;
  late VideoDetailsController details;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    engine = FakeVideoDetailsEngine()
      ..byId[_a.id] = _details('A')
      ..byId[_b.id] = _details('B');
    mediaEngine = FakeMediaEngine();
    nowPlaying = NowPlayingController(
      player: PlayerController(engine: FakePlayerEngine()),
      downloads: DownloadController(engine: mediaEngine, folders: DownloadFoldersController()),
      history: WatchHistoryController(store: FakeWatchHistoryStore()),
    );
    details = VideoDetailsController(engine: engine, nowPlaying: nowPlaying);
  });

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('espera las pistas antes de pedir los datos del video', () async {
    final analysis = Completer<MediaInfo>();
    mediaEngine.gates[_a.url] = analysis;
    final opening = nowPlaying.open(_a);
    await settle();
    expect(mediaEngine.analyzed, [_a.url]);
    expect(engine.requested, isEmpty);

    analysis.complete(mediaInfo(_a.url));
    await opening;
    await settle();
    expect(details.details?.channel.name, 'A');
    expect(engine.requested, [_a.id]);
  });

  test('cerrar durante el análisis descarta la consulta de datos pendiente', () async {
    final analysis = Completer<MediaInfo>();
    mediaEngine.gates[_a.url] = analysis;
    final opening = nowPlaying.open(_a);
    await nowPlaying.close();
    analysis.complete(mediaInfo(_a.url));
    await opening;
    expect(engine.requested, isEmpty);
    expect(details.details, isNull);
  });

  test('una verificación aplaza los datos hasta que se pueda reproducir el video', () async {
    final rejected = Completer<MediaInfo>();
    mediaEngine.gates[_a.url] = rejected;
    final opening = nowPlaying.open(_a);
    rejected.completeError(const YouTubeVerificationRequired());
    await opening;
    expect(engine.requested, isEmpty);

    mediaEngine.gates.remove(_a.url);
    await nowPlaying.retry();
    await settle();
    expect(engine.requested, [_a.id]);
    expect(details.details?.channel.name, 'A');
  });

  test('restaura los detalles guardados aunque la verificación siga activa', () async {
    final rejected = Completer<MediaInfo>();
    mediaEngine.gates[_a.url] = rejected;
    final opening = nowPlaying.open(_a);
    rejected.completeError(const YouTubeVerificationRequired());
    await opening;

    engine.savedById[_b.id] = _details('B guardado');
    mediaEngine.gates[_b.url] = Completer<MediaInfo>()..complete(mediaInfo(_b.url, fromCache: true));
    await nowPlaying.open(_b);
    await settle();
    expect(nowPlaying.verificationPending, isTrue);
    expect(details.details?.channel.name, 'B guardado');
    expect(engine.requested, isEmpty);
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
    engine.gates[_b.id] = Completer<VideoDetails>();
    await nowPlaying.open(_a);
    expect(details.isLoading, isTrue);
    await nowPlaying.open(_b);
    engine.gates[_a.id]!.complete(_details('A'));
    await settle();
    expect(details.isLoading, isTrue);
    expect(details.details, isNull);

    engine.gates[_b.id]!.complete(_details('B'));
    await settle();
    expect(details.isLoading, isFalse);
    expect(details.details?.channel.name, 'B');
  });

  test('si falla no hay datos y el video sigue', () async {
    engine.byId.remove(_a.id);
    await nowPlaying.open(_a);
    await settle();
    expect(details.isLoading, isFalse);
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
