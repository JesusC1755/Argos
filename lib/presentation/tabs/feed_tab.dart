import 'package:flutter/material.dart';

import '../app_services.dart';
import '../navigation.dart';
import '../widgets/video_tile.dart';

/// Inicio: las novedades de los canales suscritos, con el acceso a la búsqueda.
class FeedTab extends StatelessWidget {
  final AppServices services;

  const FeedTab({super.key, required this.services});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset('assets/images/argos_logo.png', width: 32, height: 32, filterQuality: FilterQuality.medium),
            const SizedBox(width: 10),
            const Text('Argos'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Buscar',
            icon: const Icon(Icons.search_rounded),
            onPressed: () => openSearch(context, services),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([services.feed, services.subscriptions, services.watchHistory]),
        builder: (context, _) => _body(context),
      ),
    );
  }

  Widget _body(BuildContext context) {
    final feed = services.feed;
    if (!services.subscriptions.isLoaded) return const SizedBox.shrink();
    if (services.subscriptions.channels.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Suscríbete a canales para ver aquí sus novedades', textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(onPressed: () => openSearch(context, services), child: const Text('Buscar')),
            ],
          ),
        ),
      );
    }
    if (feed.items.isEmpty && feed.isLoading) return const Center(child: CircularProgressIndicator());

    return RefreshIndicator(
      onRefresh: feed.refresh,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: feed.items.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) return _failures(context, feed.failedChannels);
          final video = feed.items[index - 1];
          return VideoTile(
            video: video,
            progress: services.watchHistory.progressOf(video.id),
            onTap: () => openVideo(context, services, video),
          );
        },
      ),
    );
  }

  Widget _failures(BuildContext context, int failed) {
    if (failed == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Text(
        failed == 1 ? 'No se pudo cargar 1 canal. Desliza hacia abajo para reintentar.' : 'No se pudieron cargar $failed canales. Desliza hacia abajo para reintentar.',
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      ),
    );
  }
}
