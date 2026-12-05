import 'package:flutter/material.dart';

import '../app_services.dart';
import '../controllers/search_results_controller.dart';
import '../widgets/search_field.dart';
import '../widgets/video_tile.dart';
import 'watch_screen.dart';

/// Resultados de una búsqueda; al llegar al final de la lista carga más.
class SearchResultsScreen extends StatefulWidget {
  final AppServices services;
  final String query;

  const SearchResultsScreen({super.key, required this.services, required this.query});

  @override
  State<SearchResultsScreen> createState() => _SearchResultsScreenState();
}

class _SearchResultsScreenState extends State<SearchResultsScreen> {
  static const double _loadMoreDistance = 600;

  late final SearchResultsController _results = SearchResultsController(engine: widget.services.search)
    ..search(widget.query);
  late final TextEditingController _query = TextEditingController(text: widget.query);
  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < _loadMoreDistance) _results.loadMore();
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _query.dispose();
    _results.dispose();
    super.dispose();
  }

  void _search(String query) {
    final text = query.trim();
    if (text.isEmpty) return;
    widget.services.history.add(text);
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _results.search(text);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: SearchField(controller: _query, onSubmitted: _search)),
      body: ListenableBuilder(listenable: _results, builder: (context, _) => _body()),
    );
  }

  Widget _body() {
    if (_results.isLoading) return const Center(child: CircularProgressIndicator());
    if (_results.items.isEmpty) {
      return _Message(
        text: _results.error ?? 'Sin resultados para "${_results.query}"',
        onRetry: _results.error == null ? null : () => _results.search(_results.query),
      );
    }
    return ListView.builder(
      controller: _scroll,
      itemCount: _results.items.length + 1,
      itemBuilder: (context, index) {
        if (index < _results.items.length) {
          final video = _results.items[index];
          return VideoTile(
            video: video,
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => WatchScreen(services: widget.services, video: video),
            )),
          );
        }
        return _footer();
      },
    );
  }

  Widget _footer() {
    if (_results.isLoadingMore) {
      return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
    }
    if (_results.error != null) {
      return _Message(text: _results.error!, onRetry: _results.loadMore);
    }
    return const SizedBox(height: 24);
  }
}

class _Message extends StatelessWidget {
  final String text;
  final VoidCallback? onRetry;

  const _Message({required this.text, this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(text, textAlign: TextAlign.center),
            if (onRetry != null) TextButton(onPressed: onRetry, child: const Text('Reintentar')),
          ],
        ),
      ),
    );
  }
}
