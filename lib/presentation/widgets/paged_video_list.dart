import 'package:flutter/material.dart';

import '../../domain/models/video_summary.dart';
import '../app_services.dart';
import '../controllers/paged_videos_controller.dart';
import '../navigation.dart';
import 'video_tile.dart';

/// Lista de videos que carga más al acercarse al final, con su estado de carga, vacío y error.
/// Sirve para los resultados de búsqueda y para los videos de un canal.
class PagedVideoList extends StatefulWidget {
  final AppServices services;
  final PagedVideosController controller;

  /// Se muestra encima de los videos, dentro de la misma lista.
  final Widget? header;
  final String emptyText;
  final bool insetVideoTiles;

  /// Lo que hace "Reintentar" cuando falla la primera página.
  final VoidCallback onRetry;

  const PagedVideoList({
    super.key,
    required this.services,
    required this.controller,
    required this.emptyText,
    required this.onRetry,
    this.header,
    this.insetVideoTiles = false,
  });

  @override
  State<PagedVideoList> createState() => _PagedVideoListState();
}

class _PagedVideoListState extends State<PagedVideoList> {
  static const double _loadMoreDistance = 600;

  final ScrollController _scroll = ScrollController();

  PagedVideosController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < _loadMoreDistance) _controller.loadMore();
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_controller, widget.services.watchHistory]),
      builder: (context, _) {
        if (_controller.isLoading) return const Center(child: CircularProgressIndicator());
        final items = _controller.items;
        final headers = widget.header == null ? 0 : 1;
        final body = items.isEmpty ? 1 : items.length + 1;
        return ListView.builder(
          controller: _scroll,
          itemCount: headers + body,
          itemBuilder: (context, index) {
            if (index < headers) return widget.header;
            final i = index - headers;
            if (items.isEmpty) return _emptyMessage();
            if (i < items.length) return _tile(context, items[i]);
            return _footer();
          },
        );
      },
    );
  }

  Widget _tile(BuildContext context, VideoSummary video) => VideoTile(
        video: video,
        inset: widget.insetVideoTiles,
        progress: widget.services.watchHistory.progressOf(video.id),
        onTap: () => openVideo(widget.services, video),
      );

  Widget _emptyMessage() {
    final error = _controller.error;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Text(error ?? widget.emptyText, textAlign: TextAlign.center),
          if (error != null) TextButton(onPressed: widget.onRetry, child: const Text('Reintentar')),
        ],
      ),
    );
  }

  Widget _footer() {
    if (_controller.isLoadingMore) {
      return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
    }
    final error = _controller.error;
    if (error != null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Text(error, textAlign: TextAlign.center),
            TextButton(onPressed: _controller.loadMore, child: const Text('Reintentar')),
          ],
        ),
      );
    }
    return const SizedBox(height: 24);
  }
}
