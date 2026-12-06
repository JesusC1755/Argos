import 'dart:async';

import 'package:argos/domain/models/channel_info.dart';
import 'package:argos/domain/models/search_page.dart';
import 'package:argos/domain/models/video_summary.dart';
import 'package:argos/domain/ports/channel_engine_port.dart';
import 'package:argos/domain/ports/search_engine_port.dart';
import 'package:argos/presentation/controllers/search_results_controller.dart';
import 'package:flutter_test/flutter_test.dart';

VideoSummary _v(String id) => VideoSummary(id: id, title: id, channel: 'c', duration: const Duration(minutes: 1));

VideoSummary _by(String id, String channel, String channelId) =>
    VideoSummary(id: id, title: id, channel: channel, channelId: channelId, duration: const Duration(minutes: 1));

/// Canales que responden cuando el test lo decide, para comprobar que la lista no espera por ellos.
class _FakeChannels implements IChannelEngine {
  final requested = <String>[];
  final gates = <Completer<ChannelPage>>[];
  Object? failure;

  @override
  Future<ChannelPage> videos(String channelId) {
    requested.add(channelId);
    if (failure != null) return Future.error(failure!);
    if (gates.isNotEmpty) return gates.removeAt(0).future;
    return Future.value(ChannelPage(info: ChannelInfo(id: channelId, name: 'Canal $channelId'), page: const SearchPage(items: [])));
  }

  @override
  Future<SearchPage> more(String token, ChannelInfo channel) async => const SearchPage(items: []);
}

class _FakeEngine implements ISearchEngine {
  final searches = <String>[];
  /// Si no está vacía, cada búsqueda espera al siguiente completer (para controlar el orden de respuesta).
  final completers = <Completer<SearchPage>>[];
  Object? failure;
  final pages = <String, SearchPage>{};

  @override
  Future<SearchPage> search(String query) {
    searches.add(query);
    if (completers.isNotEmpty) return completers.removeAt(0).future;
    if (failure != null) return Future.error(failure!);
    return Future.value(pages['first']!);
  }

  @override
  Future<List<String>> suggestions(String query) async => const [];

  @override
  Future<SearchPage> more(String token) {
    if (failure != null) return Future.error(failure!);
    return Future.value(pages[token]!);
  }
}

void main() {
  late _FakeEngine engine;
  late _FakeChannels channels;
  late SearchResultsController results;

  setUp(() {
    engine = _FakeEngine()
      ..pages['first'] = SearchPage(items: [_v('a'), _v('b')], nextToken: 'T2')
      ..pages['T2'] = SearchPage(items: [_v('b'), _v('c')], nextToken: null);
    channels = _FakeChannels();
    results = SearchResultsController(engine: engine, channels: channels);
  });

  test('busca, y cargar más añade sin repetir y termina sin token', () async {
    await results.search('  ryan  ');
    expect(engine.searches, ['ryan']);
    expect(results.items.map((v) => v.id), ['a', 'b']);
    expect(results.hasMore, isTrue);

    await results.loadMore();
    expect(results.items.map((v) => v.id), ['a', 'b', 'c']);
    expect(results.hasMore, isFalse);

    await results.loadMore();
    expect(results.items, hasLength(3));
  });

  group('canal destacado', () {
    const shakira = ChannelInfo(id: 'UC1', name: 'Shakira', handle: '@Shakira');

    test('la primera página lo trae y cargar más no lo borra ni lo repite', () async {
      engine.pages['first'] = SearchPage(items: [_v('a')], nextToken: 'T2', featuredChannel: shakira);
      await results.search('shakira');
      expect(results.featuredChannel, shakira);

      await results.loadMore();
      expect(results.featuredChannel, shakira);
    });

    test('una búsqueda sin canal no lo trae', () async {
      await results.search('recetas');
      expect(results.featuredChannel, isNull);
    });

    test('al buscar otra cosa desaparece el canal de la búsqueda anterior', () async {
      engine.pages['first'] = SearchPage(items: [_v('a')], featuredChannel: shakira);
      await results.search('shakira');
      engine.pages['first'] = SearchPage(items: [_v('b')]);
      await results.search('recetas');
      expect(results.featuredChannel, isNull);
    });

    test('la respuesta tardía de una búsqueda anterior no deja su canal', () async {
      final slow = Completer<SearchPage>();
      final fast = Completer<SearchPage>();
      engine.completers.addAll([slow, fast]);

      final first = results.search('shakira');
      final second = results.search('recetas');
      fast.complete(SearchPage(items: [_v('nueva')]));
      await second;
      slow.complete(SearchPage(items: [_v('vieja')], featuredChannel: shakira));
      await first;

      expect(results.featuredChannel, isNull);
    });

    test('si la búsqueda falla no queda canal', () async {
      engine.failure = Exception('sin red');
      await results.search('x');
      expect(results.featuredChannel, isNull);
    });
  });

  group('canal deducido de lo que se busca', () {
    Future<void> settle() => Future<void>.delayed(Duration.zero);

    setUp(() {
      engine.pages['first'] = SearchPage(items: [_by('a', 'Shakira', 'UC1'), _by('b', 'Otro', 'UC2')]);
    });

    test('si lo escrito nombra al canal de un resultado, se muestra aunque se busque una canción', () async {
      await results.search('Shakira dai dai');
      await settle();
      expect(channels.requested, ['UC1']);
      expect(results.featuredChannel?.id, 'UC1');
    });

    test('la lista de videos no espera por el canal', () async {
      final gate = Completer<ChannelPage>();
      channels.gates.add(gate);
      await results.search('shakira dai dai');
      expect(results.items, hasLength(2));
      expect(results.isLoading, isFalse);
      expect(results.featuredChannel, isNull);

      gate.complete(const ChannelPage(info: ChannelInfo(id: 'UC1', name: 'Shakira'), page: SearchPage(items: [])));
      await settle();
      expect(results.featuredChannel?.name, 'Shakira');
    });

    test('avisa cuando llega el canal para que aparezca la tarjeta', () async {
      var notified = 0;
      await results.search('shakira dai dai');
      results.addListener(() => notified++);
      await settle();
      expect(notified, 1);
    });

    test('si YouTube ya destacó un canal no se pide otro', () async {
      engine.pages['first'] = SearchPage(
        items: [_by('a', 'Shakira', 'UC1')],
        featuredChannel: const ChannelInfo(id: 'UCoficial', name: 'Shakira'),
      );
      await results.search('shakira');
      await settle();
      expect(results.featuredChannel?.id, 'UCoficial');
      expect(channels.requested, isEmpty);
    });

    test('si lo escrito no nombra a ningún canal de los resultados no hay tarjeta ni petición', () async {
      await results.search('recetas fáciles');
      await settle();
      expect(results.featuredChannel, isNull);
      expect(channels.requested, isEmpty);
    });

    test('si falla pedir el canal los videos siguen y no hay tarjeta', () async {
      channels.failure = Exception('sin red');
      await results.search('shakira dai dai');
      await settle();
      expect(results.items, hasLength(2));
      expect(results.featuredChannel, isNull);
      expect(results.error, isNull);
    });

    test('el canal que llega tarde de una búsqueda anterior no se pone en la nueva', () async {
      final slow = Completer<ChannelPage>();
      channels.gates.add(slow);
      await results.search('shakira dai dai');

      engine.pages['first'] = SearchPage(items: [_by('c', 'Receta', 'UC3')]);
      await results.search('otra cosa');
      slow.complete(const ChannelPage(info: ChannelInfo(id: 'UC1', name: 'Shakira'), page: SearchPage(items: [])));
      await settle();

      expect(results.featuredChannel, isNull);
    });
  });

  test('una búsqueda vacía no hace nada', () async {
    await results.search('   ');
    expect(engine.searches, isEmpty);
  });

  test('un error de búsqueda se muestra y no deja resultados', () async {
    engine.failure = Exception('sin red');
    await results.search('x');
    expect(results.error, contains('sin red'));
    expect(results.items, isEmpty);
    expect(results.isLoading, isFalse);
  });

  test('un error al cargar más conserva lo que ya había y se puede reintentar', () async {
    await results.search('x');
    engine.failure = Exception('corte');
    await results.loadMore();
    expect(results.error, contains('corte'));
    expect(results.items, hasLength(2));
    expect(results.hasMore, isTrue);

    engine.failure = null;
    await results.loadMore();
    expect(results.error, isNull);
    expect(results.items, hasLength(3));
  });

  test('la respuesta tardía de una búsqueda anterior no pisa a la nueva', () async {
    final slow = Completer<SearchPage>();
    final fast = Completer<SearchPage>();
    engine.completers.addAll([slow, fast]);

    final first = results.search('lenta');
    final second = results.search('rápida');
    fast.complete(SearchPage(items: [_v('nueva')]));
    await second;
    slow.complete(SearchPage(items: [_v('vieja')]));
    await first;

    expect(results.items.map((v) => v.id), ['nueva']);
    expect(results.query, 'rápida');
    expect(results.isLoading, isFalse);
  });
}
