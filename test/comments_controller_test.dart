import 'dart:async';

import 'package:argos/domain/models/channel_info.dart';
import 'package:argos/domain/models/comment.dart';
import 'package:argos/domain/models/media_info.dart';
import 'package:argos/domain/models/player_state.dart';
import 'package:argos/domain/models/video_details.dart';
import 'package:argos/domain/ports/media_engine_port.dart';
import 'package:argos/presentation/controllers/comments_controller.dart';
import 'package:argos/presentation/controllers/download_controller.dart';
import 'package:argos/presentation/controllers/download_folders_controller.dart';
import 'package:argos/presentation/controllers/now_playing_controller.dart';
import 'package:argos/presentation/controllers/player_controller.dart';
import 'package:argos/presentation/controllers/video_details_controller.dart';
import 'package:argos/presentation/controllers/watch_history_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

Comment _c(String id) => Comment(id: id, author: '@$id', text: 'texto $id');

const _owner = ChannelInfo(id: 'UCdueno', name: 'Dueño');

VideoDetails _details({String? token, String? count}) => VideoDetails(
    channel: _owner, commentsToken: token, commentsCountText: count);

void main() {
  late FakeVideoDetailsEngine details;
  late FakeCommentsEngine engine;
  late NowPlayingController nowPlaying;
  late FakePlayerEngine playerEngine;
  late CommentsController comments;
  late FakeMediaEngine mediaEngine;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    details = FakeVideoDetailsEngine();
    engine = FakeCommentsEngine();
    playerEngine = FakePlayerEngine();
    mediaEngine = FakeMediaEngine();
    final player = PlayerController(engine: playerEngine);
    nowPlaying = NowPlayingController(
      player: player,
      downloads: DownloadController(
          engine: mediaEngine, folders: DownloadFoldersController()),
      history: WatchHistoryController(store: FakeWatchHistoryStore()),
    );
    comments = CommentsController(
      engine: engine,
      details: VideoDetailsController(engine: details, nowPlaying: nowPlaying),
      player: player,
      automaticRequestsPaused: () => nowPlaying.verificationPending,
    );
  });

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  Future<void> openCachedDuringVerification() async {
    final rejected = video('bbbbbbbbbbb');
    mediaEngine.gates[rejected.url] = Completer<MediaInfo>();
    final opening = nowPlaying.open(rejected);
    mediaEngine.gates[rejected.url]!.completeError(const YouTubeVerificationRequired());
    await opening;

    final cached = video('aaaaaaaaaaa');
    mediaEngine.gates[cached.url] = Completer<MediaInfo>()..complete(mediaInfo(cached.url, fromCache: true));
    await nowPlaying.open(cached);
    playerEngine.controller.add(const PlayerState(isPlaying: true));
    await settle();
  }

  test('muestra comentarios guardados aunque falten los detalles y esté activa la verificación', () async {
    engine.savedByVideo['aaaaaaaaaaa'] = CommentsPage(comments: [_c('guardado')]);
    await openCachedDuringVerification();

    expect(comments.isVisible, isTrue);
    expect(comments.comments.single.id, 'guardado');
    await comments.ensureLoaded();
    expect(details.requested, isEmpty);
    expect(engine.requested, isEmpty);
  });

  test('cargar comentarios manualmente obtiene el token cuando faltan los detalles', () async {
    details.byId['aaaaaaaaaaa'] = _details(token: 'T1');
    engine.pages['T1'] = CommentsPage(comments: [_c('manual')]);
    await openCachedDuringVerification();
    expect(comments.canRequest, isTrue);
    expect(details.requested, isEmpty);
    expect(engine.requested, isEmpty);

    await Future.wait([comments.ensureLoaded(), comments.ensureLoaded()]);
    expect(details.requested, ['aaaaaaaaaaa']);
    expect(engine.requested, ['T1']);
    expect(comments.comments.single.id, 'manual');
  });

  /// Abre el video y, salvo que se diga lo contrario, lo deja sonando: los comentarios esperan a eso.
  Future<void> open(VideoDetails data,
      {String id = 'aaaaaaaaaaa', bool playing = true}) async {
    details.byId[id] = data;
    await nowPlaying.open(video(id));
    await settle();
    if (playing) playerEngine.controller.add(const PlayerState(isPlaying: true));
    await settle();
  }

  test('al llegar los datos del video pide la primera página de comentarios',
      () async {
    engine.pages['T1'] = CommentsPage(
        comments: [_c('a'), _c('b')],
        nextToken: 'T2',
        countText: '2.463 comentarios');
    await open(_details(token: 'T1', count: '2,4 M'));
    expect(engine.requested, ['T1']);
    expect(comments.comments.map((c) => c.id), ['a', 'b']);
    expect(comments.hasMore, isTrue);
    expect(comments.isLoading, isFalse);
    expect(comments.isVisible, isTrue);
  });

  test('no pide los comentarios hasta que el video suena', () async {
    engine.pages['T1'] = CommentsPage(comments: [_c('a')]);
    await open(_details(token: 'T1'), playing: false);
    expect(engine.requested, isEmpty);
    expect(comments.isLoading, isTrue);
    expect(comments.isVisible, isTrue);

    playerEngine.controller.add(const PlayerState(isPlaying: true));
    await settle();
    expect(engine.requested, ['T1']);
    expect(comments.comments, hasLength(1));
  });

  test('abrir la lista antes de que suene los pide enseguida, una sola vez',
      () async {
    engine.pages['T1'] = CommentsPage(comments: [_c('a')]);
    await open(_details(token: 'T1'), playing: false);
    await comments.ensureLoaded();
    await comments.ensureLoaded();
    playerEngine.controller.add(const PlayerState(isPlaying: true));
    await settle();
    expect(engine.requested, ['T1']);
    expect(comments.comments, hasLength(1));
  });

  test('si el video no llega a sonar ni se abre la lista, no se pide nada',
      () async {
    engine.pages['T1'] = CommentsPage(comments: [_c('a')]);
    await open(_details(token: 'T1'), playing: false);
    playerEngine.controller.add(const PlayerState(isBuffering: true));
    await settle();
    expect(engine.requested, isEmpty);
  });

  test('el contador es el corto del video, y si falta el total de YouTube',
      () async {
    engine.pages['T1'] =
        CommentsPage(comments: [_c('a')], countText: '2.463 comentarios');
    await open(_details(token: 'T1', count: '2,4 M'));
    expect(comments.countText, '2,4 M');

    engine.pages['T1b'] =
        CommentsPage(comments: [_c('a')], countText: '2.463 comentarios');
    await open(_details(token: 'T1b'), id: 'bbbbbbbbbbb');
    expect(comments.countText, '2.463 comentarios');
  });

  test('un video sin token de comentarios no pide nada y oculta la tarjeta',
      () async {
    await open(_details());
    expect(engine.requested, isEmpty);
    expect(comments.isVisible, isFalse);
    expect(comments.isLoading, isFalse);
  });

  test('un video con comentarios que no tiene ninguno oculta la tarjeta',
      () async {
    engine.pages['T1'] = const CommentsPage(comments: []);
    await open(_details(token: 'T1'));
    expect(comments.isVisible, isFalse);
  });

  test('mientras cargan la primera página la tarjeta ya se ve', () async {
    engine.gates['T1'] = Completer<CommentsPage>();
    await open(_details(token: 'T1'));
    expect(comments.isLoading, isTrue);
    expect(comments.isVisible, isTrue);
    engine.gates['T1']!.complete(CommentsPage(comments: [_c('a')]));
    await settle();
    expect(comments.isLoading, isFalse);
  });

  test('cargar más añade sin repetir y termina sin token', () async {
    engine.pages['T1'] =
        CommentsPage(comments: [_c('a'), _c('b')], nextToken: 'T2');
    engine.pages['T2'] = CommentsPage(comments: [_c('b'), _c('c')]);
    await open(_details(token: 'T1'));

    await comments.loadMore();
    expect(comments.comments.map((c) => c.id), ['a', 'b', 'c']);
    expect(comments.hasMore, isFalse);

    await comments.loadMore();
    expect(engine.requested, ['T1', 'T2']);
  });

  test('un error al cargar más conserva lo que había y se puede reintentar',
      () async {
    engine.pages['T1'] = CommentsPage(comments: [_c('a')], nextToken: 'T2');
    await open(_details(token: 'T1'));
    engine.failure = Exception('corte');
    await comments.loadMore();
    expect(comments.error, contains('corte'));
    expect(comments.comments, hasLength(1));
    expect(comments.hasMore, isTrue);

    engine.failure = null;
    engine.pages['T2'] = CommentsPage(comments: [_c('b')]);
    await comments.loadMore();
    expect(comments.error, isNull);
    expect(comments.comments, hasLength(2));
  });

  test('si falla la primera página la tarjeta se queda y se puede reintentar',
      () async {
    engine.failure = Exception('sin red');
    await open(_details(token: 'T1'));
    expect(comments.error, contains('sin red'));
    expect(comments.isVisible, isTrue);

    engine.failure = null;
    engine.pages['T1'] = CommentsPage(comments: [_c('a')]);
    await comments.retry();
    expect(comments.error, isNull);
    expect(comments.comments, hasLength(1));
  });

  test('al cambiar de video se vacía y se piden los del nuevo', () async {
    engine.pages['T1'] = CommentsPage(comments: [_c('a')]);
    engine.pages['TB'] = CommentsPage(comments: [_c('z')]);
    await open(_details(token: 'T1'));
    await open(_details(token: 'TB'), id: 'bbbbbbbbbbb');
    expect(comments.comments.map((c) => c.id), ['z']);
  });

  test('la respuesta tardía del video anterior no pisa a la del actual',
      () async {
    final slow = Completer<CommentsPage>();
    engine.gates['T1'] = slow;
    engine.pages['TB'] = CommentsPage(comments: [_c('nuevo')]);
    await open(_details(token: 'T1'));
    await open(_details(token: 'TB'), id: 'bbbbbbbbbbb');
    slow.complete(CommentsPage(comments: [_c('viejo')]));
    await settle();
    expect(comments.comments.map((c) => c.id), ['nuevo']);
  });
}
