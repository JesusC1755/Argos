import 'package:flutter/material.dart';

import '../app_services.dart';
import '../controllers/related_videos_controller.dart';
import '../navigation.dart';
import 'filter_chip_bar.dart';
import 'video_tile.dart';

/// Los videos relacionados como piezas de un `CustomScrollView`: los chips de filtro (si hay más
/// de una opción), la lista y el pie con la carga o el error de "cargar más".
List<Widget> relatedVideoSlivers(AppServices services) {
  final related = services.related;
  final videos = related.visibleItems;
  final filters = related.availableFilters;
  final loadingFirst = videos.isEmpty && (related.isLoading || services.videoDetails.isLoading);
  return [
    if (filters.length > 1)
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: FilterChipBar<RelatedFilter>(
            options: filters,
            selected: related.filter,
            label: (filter) => _label(filter, related.channelName),
            onSelected: related.select,
            useFeedStyle: true,
          ),
        ),
      ),
    SliverPadding(
      padding: const EdgeInsets.only(top: 8),
      sliver: loadingFirst
          ? const SliverToBoxAdapter(child: VideoListSkeleton(inset: true, count: 2))
          : SliverList.builder(
              itemCount: videos.length,
              itemBuilder: (context, index) {
                final video = videos[index];
                return VideoTile(
                  video: video,
                  inset: true,
                  progress: services.watchHistory.progressOf(video.id),
                  onTap: () => openVideo(services, video),
                );
              },
            ),
    ),
    SliverToBoxAdapter(child: _RelatedFooter(services)),
  ];
}

String _label(RelatedFilter filter, String? channelName) => switch (filter) {
      RelatedFilter.all => 'Todos',
      RelatedFilter.subscribed => 'De tus suscripciones',
      RelatedFilter.sameChannel => 'De ${channelName ?? 'este canal'}',
    };

class _RelatedFooter extends StatelessWidget {
  final AppServices services;

  const _RelatedFooter(this.services);

  @override
  Widget build(BuildContext context) {
    final related = services.related;
    if (related.isLoadingMore) {
      return const VideoListSkeleton(inset: true, count: 1);
    }
    final error = related.error;
    if (error == null) return const SizedBox(height: 24);
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Text(error, textAlign: TextAlign.center),
          TextButton(
              onPressed: related.loadMore, child: const Text('Reintentar')),
        ],
      ),
    );
  }
}
