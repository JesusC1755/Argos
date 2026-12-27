import 'dart:async';

import 'package:argos/domain/models/channel_info.dart';
import 'package:argos/domain/models/search_page.dart';
import 'package:argos/domain/models/video_details.dart';
import 'package:argos/domain/models/video_summary.dart';
import 'package:argos/domain/models/video_topic.dart';
import 'package:argos/domain/ports/home_feed_store_port.dart';
import 'package:argos/presentation/controllers/feed_controller.dart';
import 'package:argos/presentation/controllers/home_feed_controller.dart';
import 'package:argos/presentation/controllers/search_history_controller.dart';
import 'package:argos/presentation/controllers/subscriptions_controller.dart';
import 'package:argos/presentation/controllers/watch_history_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

const _channel = ChannelInfo(id: 'UC1', name: 'Canal');

/// Videos con id de la forma `<prefijo><n>`.
List<VideoSummary> _videos(String prefix, int count) => [for (var i = 1; i <= count; i++) video('$prefix$i')];

VideoDetails _related(List<VideoSummary> related) => VideoDetails(channel: _channel, related: related);

class _MemoryHomeFeedStore implements IHomeFeedStore {
  HomeFeedSnapshot? saved;

  @override
  Future<HomeFeedSnapshot?> read() async => saved;

  @override
  Future<void> replace(HomeFeedSnapshot snapshot) async => saved = snapshot;
}

void main() {
  late FakeSearchEngine search;
  late FakeVideoDetailsEngine details;
  late FakeChannelEngine channels;
  late SubscriptionsController subscriptions;
  late FeedController feed;
  late WatchHistoryController history;
  late SearchHistoryController searches;
  late DateTime now;
  late bool automaticPaused;
  late HomeFeedController home;

  HomeFeedController openHome({IHomeFeedStore? store}) => HomeFeedController(
        search: search,
        details: details,
        feed: feed,
        subscriptions: subscriptions,
        history: history,
        searches: searches,
        automaticRequestsPaused: () => automaticPaused,
        store: store,
        now: () => now,
      );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    search = FakeSearchEngine();
    details = FakeVideoDetailsEngine();
    channels = FakeChannelEngine();
    subscriptions = SubscriptionsController(store: FakeSubscriptionStore());
    feed = FeedController(engine: channels, subscriptions: subscriptions);
    await feed.start();
    history = WatchHistoryController(store: FakeWatchHistoryStore());
    searches = SearchHistoryController();
    now = DateTime(2026, 12, 5, 12);
    automaticPaused = false;
    home = openHome();
  });

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  List<String> ids() => home.items.map((v) => v.id).toList();

  group('instalación nueva', () {
    test('se llena con las búsquedas de arranque', () async {
      for (final query in HomeFeedController.seedQueries) {
        search.results[query] = _videos(query.substring(0, 1), 2);
      }
      await home.refreshIfStale();
      expect(search.requested, HomeFeedController.seedQueries);
      expect(ids(), ['m1', 'n1', 't1', 'm2', 'n2', 't2']);
      expect(home.isLoading, isFalse);
    });

    test('con alguna señal ya no se piden las de arranque', () async {
      await searches.add('rock');
      await home.refreshIfStale();
      expect(search.requested, ['rock']);
    });

    test('al volver a Inicio puede recuperarse si la primera carga falla', () async {
      await subscriptions.subscribe(_channel);
      await settle();
      await home.refreshIfStale();
      expect(home.items, isEmpty);
      expect(home.error, isNotNull);

      channels.videosByChannel['UC1'] = [video('s1')];
      await home.refreshIfStale();
      expect(ids(), ['s1']);
      expect(home.error, isNull);
    });
  });

  group('mezcla', () {
    setUp(() async {
      channels.videosByChannel['UC1'] = [video('s1', published: 'hace 1 día'), video('s2', published: 'hace 2 días')];
      await subscriptions.subscribe(_channel);
      await settle();
      await history.record(video('w1'));
      details.byId['w1'] = _related(_videos('r', 2));
      search.results['rock'] = _videos('k', 2);
      await searches.add('rock');
    });

    test('intercala suscripciones, parecidos a lo visto y búsquedas', () async {
      await home.refreshIfStale();
      expect(ids(), ['s1', 'r1', 'k1', 's2', 'r2', 'k2']);
    });

    test('quita lo ya visto y no repite', () async {
      details.byId['w1'] = _related([video('s1'), video('r2'), video('r2')]);
      await home.refreshIfStale();
      await history.record(video('k1'));
      expect(ids(), ['s1', 's2', 'r2', 'k2']);
    });

    test('toma relacionados de los 5 últimos videos vistos y 3 búsquedas como mucho', () async {
      for (var i = 2; i <= 7; i++) {
        await history.record(video('w$i'));
        details.byId['w$i'] = _related(const []);
      }
      for (final query in ['uno', 'dos', 'tres', 'cuatro']) {
        await searches.add(query);
      }
      await home.refreshIfStale();
      expect(details.requested.toSet(), {'w7', 'w6', 'w5', 'w4', 'w3'});
      expect(search.requested.toSet(), {'cuatro', 'tres', 'dos'});
    });

    test('pide como mucho 3 cosas a la vez', () async {
      for (var i = 2; i <= 5; i++) {
        await history.record(video('w$i'));
        details.gates['w$i'] = Completer<VideoDetails>();
      }
      details.gates['w1'] = Completer<VideoDetails>();
      for (final query in ['uno', 'dos']) {
        await searches.add(query);
      }
      final started = home.refreshIfStale();
      await settle();
      expect(details.requested.length + search.requested.length, 3);

      details.gates['w5']!.complete(_related(const []));
      await settle();
      expect(details.requested.length + search.requested.length, 4);

      for (final gate in details.gates.values) {
        if (!gate.isCompleted) gate.complete(_related(const []));
      }
      await started;
    });

    test('una fuente que falla no tumba a las demás ni da error', () async {
      search.failing.add('rock');
      await home.refreshIfStale();
      expect(ids(), ['s1', 'r1', 's2', 'r2']);
      expect(home.error, isNull);
    });

    test('si todo falla y no hay nada que enseñar, avisa', () async {
      await subscriptions.unsubscribe('UC1');
      await settle();
      search.failing.add('rock');
      details.byId.clear();
      await home.refreshIfStale();
      expect(home.items, isEmpty);
      expect(home.error, isNotNull);
    });
  });

  group('caché', () {
    setUp(() async {
      search.results['rock'] = _videos('k', 1);
      await searches.add('rock');
      await home.refreshIfStale();
      search.requested.clear();
    });

    test('antes de 30 minutos no se vuelve a pedir', () async {
      now = now.add(const Duration(minutes: 29));
      await home.refreshIfStale();
      expect(search.requested, isEmpty);
    });

    test('pasados 30 minutos sí', () async {
      now = now.add(const Duration(minutes: 31));
      await home.refreshIfStale();
      expect(search.requested, ['rock']);
    });

    test('conserva Inicio durante la verificación y lo renueva al reanudarse', () async {
      automaticPaused = true;
      now = now.add(const Duration(hours: 2));
      await home.refreshIfStale();
      expect(search.requested, isEmpty);
      expect(ids(), ['k1']);

      automaticPaused = false;
      await home.refreshIfStale();
      expect(search.requested, ['rock']);
    });

    test('deslizar para actualizar lo pide todo otra vez, también las suscripciones', () async {
      await subscriptions.subscribe(_channel);
      await settle();
      channels.requested.clear();
      await home.refresh();
      expect(search.requested, ['rock']);
      expect(channels.requested, ['UC1']);
    });
  });

  group('caché al reabrir Inicio', () {
    late _MemoryHomeFeedStore store;

    setUp(() async {
      store = _MemoryHomeFeedStore();
      home.dispose();
      home = openHome(store: store);
      channels.videosByChannel['UC1'] = [video('s1')];
      await subscriptions.subscribe(_channel);
      await settle();
      search.results['rock'] = [video('k2'), video('k1')];
      await searches.add('rock');
      await home.refreshIfStale();

      home.dispose();
      feed.dispose();
      feed = FeedController(engine: channels, subscriptions: subscriptions);
      home = openHome(store: store);
      search.requested.clear();
      channels.requested.clear();
    });

    test('recupera los videos en el mismo orden antes de consultar la red', () async {
      now = now.add(const Duration(minutes: 29));
      expect(home.isLoading, isTrue);
      await home.loadCached();
      expect(ids(), ['s1', 'k2', 'k1']);
      expect(home.isLoading, isFalse);

      await home.refreshIfStale();
      expect(search.requested, isEmpty);
      expect(channels.requested, isEmpty);
      expect(store.saved!.refreshedAt, now.subtract(const Duration(minutes: 29)));
      expect(ids(), ['s1', 'k2', 'k1']);
    });

    test('al cumplirse 30 minutos mantiene la lista mientras renueva las recomendaciones', () async {
      now = now.add(const Duration(minutes: 30));
      channels.videosByChannel['UC1'] = [video('s2')];
      final gate = search.gates['rock'] = Completer<SearchPage>();
      final refreshing = home.refreshIfStale();
      await settle();

      expect(home.isLoading, isTrue);
      expect(ids(), ['s1', 'k2', 'k1']);
      expect(search.requested, ['rock']);
      gate.complete(SearchPage(items: [video('k3')]));
      await refreshing;
      expect(home.isLoading, isFalse);
      expect(ids(), ['s2', 'k3']);
      expect(store.saved!.items.map((item) => item.id), ['s2', 'k3']);
      expect(store.saved!.refreshedAt, now);
    });

    test('un fallo mantiene los videos y la fecha de la última carga exitosa', () async {
      final saved = store.saved;
      now = now.add(const Duration(minutes: 31));
      search.failing.add('rock');
      channels.videosByChannel.clear();
      await home.refreshIfStale();

      expect(ids(), ['s1', 'k2', 'k1']);
      expect(home.error, isNull);
      expect(store.saved, same(saved));

      search.failing.clear();
      search.results['rock'] = [video('k3')];
      await home.refreshIfStale();
      expect(ids(), ['k3']);
      expect(store.saved!.refreshedAt, now);
    });

    test('la actualización manual sigue disponible con una lista reciente', () async {
      now = now.add(const Duration(minutes: 5));
      search.results['rock'] = [video('k3')];
      await home.refresh();
      expect(search.requested, ['rock']);
      expect(ids(), ['s1', 'k3']);
      expect(store.saved!.refreshedAt, now);
    });

    test('el filtro de suscripciones permite cargar sus videos al seleccionarlo', () async {
      await home.refreshIfStale();
      expect(channels.requested, isEmpty);

      await home.select(HomeFilter.subscriptions);
      expect(channels.requested, ['UC1']);
      expect(ids(), ['s1']);
    });
  });

  group('filtros', () {
    /// Un video de música: «<artista> - <canción> (Video Oficial)».
    VideoSummary song(String id, String artist) => VideoSummary(
          id: id,
          title: '$artist - canción $id (Video Oficial)',
          channel: artist,
          duration: const Duration(minutes: 4),
        );

    VideoSummary game(String id) =>
        VideoSummary(id: id, title: 'Minecraft gameplay $id', channel: 'Gamer', duration: const Duration(minutes: 10));

    /// Deja visto lo bastante de videojuegos, sin canal, para que se ofrezca ese tema y su búsqueda sea la de siempre.
    Future<void> watchGames() async {
      for (var i = 0; i < 2; i++) {
        await history.record(VideoSummary(id: 'v$i', title: 'Minecraft gameplay $i', channel: '', duration: const Duration(minutes: 9)));
      }
    }

    test('sin nada solo ofrece Todos', () {
      expect(home.filters, [HomeFilter.all]);
    });

    test('ofrece Suscripciones y Seguir viendo cuando hay qué enseñar', () async {
      await subscriptions.subscribe(_channel);
      await history.savePosition(video('w1'), const Duration(minutes: 3));
      expect(home.filters, [HomeFilter.all, HomeFilter.subscriptions, HomeFilter.resume]);
    });

    test('Seguir viendo enseña solo los videos a medias', () async {
      await history.savePosition(video('mitad'), const Duration(minutes: 3));
      await history.savePosition(video('inicio'), const Duration(seconds: 2));
      await home.select(HomeFilter.resume);
      expect(ids(), ['mitad']);
    });

    test('Suscripciones enseña las novedades de los canales', () async {
      channels.videosByChannel['UC1'] = [video('s1')];
      await subscriptions.subscribe(_channel);
      await settle();
      await home.select(HomeFilter.subscriptions);
      expect(ids(), ['s1']);
    });

    group('temas', () {
      test('los videos vistos se agrupan en un tema, no salen uno a uno', () async {
        await history.record(song('a', 'Juanes'));
        await history.record(song('b', 'Ryan Castro'));
        expect(home.filters, [HomeFilter.all, const HomeFilter.topic(VideoTopic.music)]);
      });

      test('un solo video no basta para ofrecer un tema', () async {
        await history.record(song('a', 'Juanes'));
        expect(home.filters, [HomeFilter.all]);
      });

      test('una búsqueda cuyos resultados son de un tema también cuenta', () async {
        search.results['shakira'] = [song('a', 'Shakira'), song('b', 'Shakira'), video('otro')];
        await searches.add('shakira');
        await history.record(game('g1'));
        await home.refreshIfStale();
        // Una búsqueda de música + ningún video de música visto: pesa 1, no basta.
        expect(home.filters, [HomeFilter.all]);

        await history.record(song('c', 'Juanes'));
        expect(home.filters, contains(const HomeFilter.topic(VideoTopic.music)));
      });

      test('ofrece como mucho 4 temas, el más visto primero', () async {
        for (var i = 0; i < 3; i++) {
          await history.record(game('g$i'));
        }
        for (var i = 0; i < 4; i++) {
          await history.record(song('s$i', 'Artista'));
        }
        for (final title in ['Receta de arroz', 'Receta de sopa', 'Noticias de hoy', 'Noticias de ayer', 'Resumen del partido de fútbol', 'Gol del partido de fútbol']) {
          await history.record(VideoSummary(id: title, title: title, channel: 'c', duration: const Duration(minutes: 5)));
        }
        final topics = home.filters.map((f) => f.topic).whereType<VideoTopic>().toList();
        expect(topics.first, VideoTopic.music);
        expect(topics, hasLength(4));
      });

      test('un video de música largo cuenta también para Mixes', () async {
        for (var i = 0; i < 2; i++) {
          await history.record(VideoSummary(id: 'm$i', title: 'Salsa $i', channel: 'Orquesta - Topic', duration: const Duration(hours: 1)));
        }
        expect(home.filters.map((f) => f.topic), containsAll([VideoTopic.music, VideoTopic.mixes]));
      });

      test('al elegir un tema pide los canales que más se ven de ese tema, sin sufijos de YouTube', () async {
        await history.record(song('a', 'Juanes'));
        await history.record(song('b', 'Juanes'));
        await history.record(VideoSummary(id: 'c', title: 'Bailando (Video Oficial)', channel: 'RyanCastroVEVO', duration: const Duration(minutes: 3)));
        search.results['Juanes'] = [song('j1', 'Juanes'), song('j2', 'Juanes')];
        search.results['RyanCastro'] = [song('r1', 'Ryan Castro')];

        await home.select(const HomeFilter.topic(VideoTopic.music));
        expect(search.requested, ['Juanes', 'RyanCastro']);
        expect(ids(), ['j1', 'r1', 'j2']);
      });

      test('suma lo ya cargado que es del tema y no repite lo visto', () async {
        channels.videosByChannel['UC1'] = [song('sub', 'Shakira'), video('nada')];
        await subscriptions.subscribe(_channel);
        await settle();
        await history.record(song('a', 'Juanes'));
        await history.record(song('b', 'Juanes'));
        search.results['Juanes'] = [song('a', 'Juanes'), song('j2', 'Juanes')];

        await home.select(const HomeFilter.topic(VideoTopic.music));
        expect(ids(), ['j2', 'sub']);
      });

      test('si el tema no tiene canales ni búsquedas en que basarse usa su búsqueda de siempre', () async {
        await watchGames();
        search.results[VideoTopic.gaming.seedQuery] = [game('g1')];
        await home.select(const HomeFilter.topic(VideoTopic.gaming));
        expect(search.requested, [VideoTopic.gaming.seedQuery]);
        expect(ids(), ['g1']);
      });

      test('volver a elegir un tema ya cargado no repite la petición', () async {
        await watchGames();
        search.results[VideoTopic.gaming.seedQuery] = [game('g1')];
        await home.select(const HomeFilter.topic(VideoTopic.gaming));
        await home.select(HomeFilter.all);
        await home.select(const HomeFilter.topic(VideoTopic.gaming));
        expect(search.requested, hasLength(1));
      });

      test('si fallan las búsquedas del tema lo dice y no deja resultados', () async {
        await watchGames();
        search.failing.add(VideoTopic.gaming.seedQuery);
        await home.select(const HomeFilter.topic(VideoTopic.gaming));
        expect(home.items, isEmpty);
        expect(home.error, contains('Videojuegos'));
      });

      test('mientras llega lo del tema está cargando', () async {
        await watchGames();
        search.gates[VideoTopic.gaming.seedQuery] = Completer<SearchPage>();
        final selecting = home.select(const HomeFilter.topic(VideoTopic.gaming));
        expect(home.isLoading, isTrue);
        search.gates[VideoTopic.gaming.seedQuery]!.complete(SearchPage(items: [game('g1')]));
        await selecting;
        expect(home.isLoading, isFalse);
      });

      test('si el tema elegido deja de ofrecerse vuelve a Todos', () async {
        await history.record(song('a', 'Juanes'));
        await history.record(song('b', 'Juanes'));
        search.results['Juanes'] = [song('j1', 'Juanes')];
        await home.select(const HomeFilter.topic(VideoTopic.music));
        expect(home.filter, const HomeFilter.topic(VideoTopic.music));

        await history.clear();
        expect(home.filter, HomeFilter.all);
      });

      test('al actualizar se vuelve a pedir el tema abierto', () async {
        await watchGames();
        search.results[VideoTopic.gaming.seedQuery] = [game('g1')];
        await home.select(const HomeFilter.topic(VideoTopic.gaming));
        search.requested.clear();
        await home.refresh();
        expect(search.requested, contains(VideoTopic.gaming.seedQuery));
      });
    });
  });
}
