import 'dart:async';

import 'package:argos/domain/models/search_page.dart';
import 'package:argos/domain/ports/search_engine_port.dart';
import 'package:argos/infrastructure/youtube/suggestions_parser.dart';
import 'package:argos/presentation/controllers/search_history_controller.dart';
import 'package:argos/presentation/controllers/search_suggestions_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeEngine implements ISearchEngine {
  final asked = <String>[];
  final answers = <String, Completer<List<String>>>{};
  Object? failure;

  @override
  Future<List<String>> suggestions(String query) {
    asked.add(query);
    if (failure != null) return Future.error(failure!);
    return (answers[query] ??= Completer<List<String>>()).future;
  }

  @override
  Future<SearchPage> search(String query) => throw UnimplementedError();

  @override
  Future<SearchPage> more(String token) => throw UnimplementedError();
}

void main() {
  late _FakeEngine engine;
  late SearchHistoryController history;
  late SearchSuggestionsController suggestions;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    history = SearchHistoryController();
    await history.load();
    engine = _FakeEngine();
    suggestions = SearchSuggestionsController(engine: engine, history: history, delay: const Duration(milliseconds: 20));
  });

  tearDown(() => suggestions.dispose());

  Future<void> pause() => Future<void>.delayed(const Duration(milliseconds: 60));

  test('espera a que se deje de teclear y pregunta solo por el último texto', () async {
    suggestions
      ..onTextChanged('sh')
      ..onTextChanged('sha')
      ..onTextChanged('shakira');
    await pause();
    expect(engine.asked, ['shakira']);
  });

  test('muestra lo que sugiere YouTube', () async {
    suggestions.onTextChanged('shakira');
    await pause();
    engine.answers['shakira']!.complete(['shakira bzrp', 'shakira waka waka']);
    await pause();
    expect(suggestions.suggestions.map((s) => s.text), ['shakira bzrp', 'shakira waka waka']);
  });

  test('las recientes que coinciden van primero y no se repiten', () async {
    await history.add('shakira bzrp');
    await history.add('bad bunny');
    suggestions.onTextChanged('Shakira');
    await pause();
    engine.answers['Shakira']!.complete(['shakira y karol g', 'Shakira BZRP']);
    await pause();
    final list = suggestions.suggestions;
    expect(list.map((s) => s.text), ['shakira bzrp', 'shakira y karol g']);
    expect(list.map((s) => s.fromHistory), [true, false]);
  });

  test('descarta la respuesta de un texto que ya se cambió', () async {
    suggestions.onTextChanged('shak');
    await pause();
    suggestions.onTextChanged('shakira');
    await pause();
    engine.answers['shakira']!.complete(['shakira']);
    engine.answers['shak']!.complete(['shakti']);
    await pause();
    expect(suggestions.suggestions.map((s) => s.text), ['shakira']);
  });

  test('con el campo vacío no hay opciones', () async {
    suggestions.onTextChanged('shakira');
    await pause();
    engine.answers['shakira']!.complete(['shakira']);
    await pause();
    suggestions.onTextChanged('  ');
    expect(suggestions.suggestions, isEmpty);
  });

  test('si el servicio falla quedan solo las recientes', () async {
    await history.add('shakira bzrp');
    engine.failure = Exception('sin red');
    suggestions.onTextChanged('shakira');
    await pause();
    expect(suggestions.suggestions.map((s) => s.text), ['shakira bzrp']);
  });

  test('muestra como mucho 10 opciones', () async {
    suggestions.onTextChanged('a');
    await pause();
    engine.answers['a']!.complete([for (var i = 0; i < 20; i++) 'a$i']);
    await pause();
    expect(suggestions.suggestions, hasLength(SearchSuggestionsController.maxTotal));
  });

  group('SuggestionsParser', () {
    test('lee las sugerencias de la respuesta', () {
      expect(SuggestionsParser.parse('["shakira",["shakira","shakira bzrp"],[],{"google:suggestsubtypes":[]}]'), ['shakira', 'shakira bzrp']);
    });

    test('una respuesta inesperada no da sugerencias', () {
      expect(SuggestionsParser.parse('{}'), isEmpty);
      expect(SuggestionsParser.parse('["x"]'), isEmpty);
    });
  });
}
