import 'package:flutter/material.dart';

import '../../domain/models/channel_info.dart';
import '../../domain/models/video_summary.dart';
import '../app_services.dart';
import '../navigation.dart';
import 'video_tile.dart';

/// Lista de videos de Inicio y de Suscripciones, con "desliza para actualizar". [header] va arriba
/// y se desplaza con la lista; [emptyText] se muestra si no hay videos que enseñar.
///
/// Por defecto actualiza y espera como las novedades de los canales suscritos; Inicio indica lo
/// suyo con [onRefresh] e [isLoading], y con [showFailedChannels] en falso no cuenta canales caídos ni borrados.
class FeedVideoList extends StatelessWidget {
  final AppServices services;
  final List<VideoSummary> videos;
  final Widget? header;
  final String emptyText;
  final Future<void> Function()? onRefresh;
  final bool? isLoading;
  final bool showFailedChannels;
  final bool insetVideoTiles;

  const FeedVideoList({
    super.key,
    required this.services,
    required this.videos,
    this.header,
    this.emptyText = '',
    this.onRefresh,
    this.isLoading,
    this.showFailedChannels = true,
    this.insetVideoTiles = false,
  });

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh ?? services.feed.refresh,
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
            onTap: () => openVideo(services, video),
            inset: insetVideoTiles,
          );
        },
      ),
    );
  }

  Widget _top(BuildContext context) {
    final header = this.header;
    final failed = showFailedChannels ? services.feed.failedChannels : 0;
    final gone = showFailedChannels ? services.feed.unavailableChannels : const <ChannelInfo>[];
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
        if (gone.isNotEmpty) _unavailable(context, gone),
      ],
    );
  }

  /// Canales borrados o cerrados en YouTube: se nombran y se pueden quitar de un toque.
  Widget _unavailable(BuildContext context, List<ChannelInfo> channels) {
    final names = channels.map((c) => c.name).join(', ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              channels.length == 1 ? 'Este canal ya no existe en YouTube: $names' : 'Estos canales ya no existen en YouTube: $names',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          TextButton(onPressed: services.feed.removeUnavailable, child: const Text('Quitar')),
        ],
      ),
    );
  }

  Widget _empty(BuildContext context) {
    if (isLoading ?? services.feed.isLoading) {
      return const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()));
    }
    return Padding(padding: const EdgeInsets.all(32), child: Center(child: Text(emptyText, textAlign: TextAlign.center)));
  }
}
