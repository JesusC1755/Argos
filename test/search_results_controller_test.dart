import 'dart:async';

import 'package:argos/domain/models/search_page.dart';
import 'package:argos/domain/models/video_summary.dart';
import 'package:argos/domain/ports/search_engine_port.dart';
import 'package:argos/presentation/controllers/search_results_controller.dart';
import 'package:flutter_test/flutter_test.dart';

VideoSummary _v(String id) => VideoSummary(id: id, title: id, channel: 'c', duration: const Duration(minutes: 1));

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
  late SearchResultsController results;

  setUp(() {
    engine = _FakeEngine()
      ..pages['first'] = SearchPage(items: [_v('a'), _v('b')], nextToken: 'T2')
      ..pages['T2'] = SearchPage(items: [_v('b'), _v('c')], nextToken: null);
    results = SearchResultsController(engine: engine);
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
