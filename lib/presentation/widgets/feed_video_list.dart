import 'package:flutter/material.dart';

import '../../domain/models/video_summary.dart';
import '../app_services.dart';
import '../navigation.dart';
import 'video_tile.dart';

/// Lista de novedades de los canales suscritos, con "desliza para actualizar". [header] va arriba
/// y se desplaza con la lista; [emptyText] se muestra si no hay videos que enseñar.
class FeedVideoList extends StatelessWidget {
  final AppServices services;
  final List<VideoSummary> videos;
  final Widget? header;
  final String emptyText;

  const FeedVideoList({super.key, required this.services, required this.videos, this.header, this.emptyText = ''});

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: services.feed.refresh,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: videos.isEmpty ? 2 : videos.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) return _top(context);
          if (videos.isEmpty) return _empty(context);
          final video = videos[index - 1];
          return VideoTile(
            video: video,
            progress: services.watchHistory.progressOf(video.id),
            onTap: () => openVideo(context, services, video),
          );
        },
      ),
    );
  }

  Widget _top(BuildContext context) {
    final header = this.header;
    final failed = services.feed.failedChannels;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (header != null) header,
        if (failed > 0)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              failed == 1
                  ? 'No se pudo cargar 1 canal. Desliza hacia abajo para reintentar.'
                  : 'No se pudieron cargar $failed canales. Desliza hacia abajo para reintentar.',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
      ],
    );
  }

  Widget _empty(BuildContext context) {
    if (services.feed.isLoading) {
      return const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()));
    }
    return Padding(padding: const EdgeInsets.all(32), child: Center(child: Text(emptyText, textAlign: TextAlign.center)));
  }
}
