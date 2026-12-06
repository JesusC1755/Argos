import 'package:flutter/material.dart';

import '../app_services.dart';
import '../controllers/search_results_controller.dart';
import '../navigation.dart';
import '../widgets/paged_video_list.dart';
import '../widgets/search_field.dart';

/// Resultados de una búsqueda; al llegar al final de la lista carga más.
class SearchResultsScreen extends StatefulWidget {
  final AppServices services;
  final String query;

  const SearchResultsScreen({super.key, required this.services, required this.query});

  @override
  State<SearchResultsScreen> createState() => _SearchResultsScreenState();
}

class _SearchResultsScreenState extends State<SearchResultsScreen> {
  late final SearchResultsController _results = SearchResultsController(engine: widget.services.search, channels: widget.services.channels)
    ..search(widget.query);
  late final TextEditingController _query = TextEditingController(text: widget.query);

  @override
  void dispose() {
    _query.dispose();
    _results.dispose();
    super.dispose();
  }

  /// Tocar el campo abre la búsqueda con sus sugerencias; lo que se elija se busca aquí mismo.
  Future<void> _edit() async {
    final picked = await pickSearchQuery(context, widget.services, _results.query);
    if (picked == null) return;
    _query.text = picked;
    await _results.search(picked);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: SearchField(controller: _query, onTap: _edit)),
      body: ListenableBuilder(
        listenable: _results,
        builder: (context, _) => PagedVideoList(
          services: widget.services,
          controller: _results,
          emptyText: 'Sin resultados para "${_results.query}"',
          onRetry: () => _results.search(_results.query),
        ),
      ),
    );
  }
}
