import 'package:argos/domain/models/channel_info.dart';
import 'package:argos/domain/models/search_page.dart';
import 'package:argos/domain/models/video_details.dart';
import 'package:argos/domain/models/video_summary.dart';
import 'package:argos/presentation/controllers/download_controller.dart';
import 'package:argos/presentation/controllers/download_folders_controller.dart';
import 'package:argos/presentation/controllers/now_playing_controller.dart';
import 'package:argos/presentation/controllers/player_controller.dart';
import 'package:argos/presentation/controllers/related_videos_controller.dart';
import 'package:argos/presentation/controllers/search_history_controller.dart';
import 'package:argos/presentation/controllers/subscriptions_controller.dart';
import 'package:argos/presentation/controllers/video_details_controller.dart';
import 'package:argos/presentation/controllers/watch_history_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

VideoSummary _by(String id, String channelId) =>
    VideoSummary(id: id, title: id, channel: channelId, channelId: channelId, duration: const Duration(minutes: 3));

final _current = video('aaaaaaaaaaa');
const _owner = ChannelInfo(id: 'UCdueno', name: 'Dueño');

void main() {
  late FakeVideoDetailsEngine engine;
  late NowPlayingController nowPlaying;
  late SubscriptionsController subscriptions;
  late WatchHistoryController history;
  late RelatedVideosController related;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    engine = FakeVideoDetailsEngine();
    history = WatchHistoryController(store: FakeWatchHistoryStore());
    subscriptions = SubscriptionsController(store: FakeSubscriptionStore());
    nowPlaying = NowPlayingController(
      player: PlayerController(engine: FakePlayerEngine()),
      downloads: DownloadController(engine: FakeMediaEngine(), folders: DownloadFoldersController()),
      history: history,
    );
    related = RelatedVideosController(
      engine: engine,
      details: VideoDetailsController(engine: engine, nowPlaying: nowPlaying),
      subscriptions: subscriptions,
      history: history,
      searches: SearchHistoryController(),
    );
  });

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  Future<void> openWith(List<VideoSummary> items, {String? token}) async {
    engine.byId[_current.id] = VideoDetails(channel: _owner, related: items, relatedToken: token);
    await nowPlaying.open(_current);
    await settle();
  }

  test('al llegar los datos del video muestra sus recomendados', () async {
    await openWith([_by('x', 'UC1'), _by('y', 'UC2')], token: 'T2');
    expect(related.items.map((v) => v.id), ['x', 'y']);
    expect(related.hasMore, isTrue);
  });

  test('sin datos del video no hay recomendados', () async {
    await nowPlaying.open(_current);
    await settle();
    expect(related.items, isEmpty);
    expect(related.isLoading, isFalse);
  });

  test('cargar más pide la página con el token y añade sin repetir', () async {
    engine.morePages['T2'] = SearchPage(items: [_by('y', 'UC2'), _by('z', 'UC3')], nextToken: 'T3');
    await openWith([_by('x', 'UC1'), _by('y', 'UC2')], token: 'T2');

    await related.loadMore();
    expect(engine.moreRequested, ['T2']);
    expect(related.items.map((v) => v.id), ['x', 'y', 'z']);
    expect(related.hasMore, isTrue);
  });

  test('cada página se reordena con lo que se sabe: lo suscrito sube, lo visto baja', () async {
    await subscriptions.subscribe(const ChannelInfo(id: 'UC3', name: 'Tres'));
    await history.record(_by('x', 'UC1'));
    await openWith([_by('x', 'UC1'), _by('y', 'UC2'), _by('z', 'UC3')]);
    expect(related.items.map((v) => v.id), ['z', 'y', 'x']);
  });

  test('una página nueva se ordena aparte y queda detrás de las anteriores', () async {
    await subscriptions.subscribe(const ChannelInfo(id: 'UC9', name: 'Nueve'));
    engine.morePages['T2'] = SearchPage(items: [_by('p', 'UC8'), _by('q', 'UC9')]);
    await openWith([_by('x', 'UC1')], token: 'T2');
    await related.loadMore();
    expect(related.items.map((v) => v.id), ['x', 'q', 'p']);
  });

  test('un error al cargar más conserva la lista y se puede reintentar', () async {
    await openWith([_by('x', 'UC1')], token: 'T2');
    engine.moreFailure = Exception('corte');
    await related.loadMore();
    expect(related.error, contains('corte'));
    expect(related.items, hasLength(1));

    engine.moreFailure = null;
    engine.morePages['T2'] = SearchPage(items: [_by('y', 'UC2')]);
    await related.loadMore();
    expect(related.items, hasLength(2));
  });

  test('al cambiar de video la lista empieza de nuevo', () async {
    await openWith([_by('x', 'UC1')]);
    final other = video('bbbbbbbbbbb');
    engine.byId[other.id] = VideoDetails(channel: _owner, related: [_by('n', 'UC5')]);
    await nowPlaying.open(other);
    await settle();
    expect(related.items.map((v) => v.id), ['n']);
  });

  group('filtros', () {
    setUp(() async {
      await subscriptions.subscribe(const ChannelInfo(id: 'UC2', name: 'Dos'));
    });

    test('ofrece los filtros que tienen videos', () async {
      await openWith([_by('x', 'UC1'), _by('y', 'UC2'), _by('z', 'UCdueno')]);
      expect(related.availableFilters, [RelatedFilter.all, RelatedFilter.subscribed, RelatedFilter.sameChannel]);
    });

    test('oculta los filtros que no tienen ningún video', () async {
      await openWith([_by('x', 'UC1')]);
      expect(related.availableFilters, [RelatedFilter.all]);
    });

    test('filtra por suscripciones y por el canal del video', () async {
      await openWith([_by('x', 'UC1'), _by('y', 'UC2'), _by('z', 'UCdueno')]);

      await related.select(RelatedFilter.subscribed);
      expect(related.visibleItems.map((v) => v.id), ['y']);

      await related.select(RelatedFilter.sameChannel);
      expect(related.visibleItems.map((v) => v.id), ['z']);

      await related.select(RelatedFilter.all);
      expect(related.visibleItems, hasLength(3));
    });

    test('con un filtro que deja pocos videos pide más páginas, sin pasarse', () async {
      for (var i = 2; i <= 9; i++) {
        engine.morePages['T$i'] = SearchPage(items: [_by('v$i', 'UC1')], nextToken: 'T${i + 1}');
      }
      await openWith([_by('x', 'UC1'), _by('y', 'UC2')], token: 'T2');

      await related.select(RelatedFilter.subscribed);
      expect(engine.moreRequested, ['T2', 'T3', 'T4', 'T5']);
      expect(related.hasMore, isTrue);
    });

    test('deja de pedir en cuanto el filtro tiene suficientes videos', () async {
      engine.morePages['T2'] = SearchPage(
        items: [for (var i = 0; i < 5; i++) _by('s$i', 'UC2')],
        nextToken: 'T3',
      );
      await openWith([_by('x', 'UC1'), _by('y', 'UC2')], token: 'T2');

      await related.select(RelatedFilter.subscribed);
      expect(engine.moreRequested, ['T2']);
    });

    test('el filtro vuelve a Todos al cambiar de video', () async {
      await openWith([_by('x', 'UC1'), _by('y', 'UC2')]);
      await related.select(RelatedFilter.subscribed);
      expect(related.filter, RelatedFilter.subscribed);

      final other = video('bbbbbbbbbbb');
      engine.byId[other.id] = VideoDetails(channel: _owner, related: [_by('n', 'UC2')]);
      await nowPlaying.open(other);
      await settle();
      expect(related.filter, RelatedFilter.all);
    });

    test('si ya no queda ningún video del filtro, se ve todo', () async {
      await openWith([_by('x', 'UC1'), _by('y', 'UC2')]);
      await related.select(RelatedFilter.subscribed);
      await subscriptions.unsubscribe('UC2');
      expect(related.filter, RelatedFilter.all);
      expect(related.visibleItems, hasLength(2));
    });
  });
}
