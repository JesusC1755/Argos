import 'dart:convert';

import 'package:flutter/services.dart';

import '../domain/models/search_page.dart';
import '../domain/ports/search_engine_port.dart';
import 'youtube/search_result_parser.dart';
import 'youtube/suggestions_parser.dart';

/// Búsqueda de YouTube: la petición la hace el lado nativo (`YouTubeWeb.kt`) y aquí se interpreta.
class NativeSearchEngine implements ISearchEngine {
  static const MethodChannel _channel = MethodChannel('io.github.jesusc1755.argos/engine');

  @override
  Future<SearchPage> search(String query) => _request('search', {'query': query});

  @override
  Future<SearchPage> more(String token) => _request('searchMore', {'token': token});

  @override
  Future<List<String>> suggestions(String query) async =>
      SuggestionsParser.parse(await _channel.invokeMethod<String>('suggestions', {'query': query}) ?? '[]');

  Future<SearchPage> _request(String method, Map<String, String> arguments) async {
    final json = await _channel.invokeMethod<String>(method, arguments);
    return SearchResultParser.parse(jsonDecode(json ?? '{}') as Map<String, dynamic>);
  }
}
