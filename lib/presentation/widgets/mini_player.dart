import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../app_services.dart';
import '../navigation.dart';
import 'video_tile.dart';

/// Barra del video que sigue sonando tras salir de su pantalla: tocarla vuelve a él.
class MiniPlayer extends StatelessWidget {
  final AppServices services;

  const MiniPlayer({super.key, required this.services});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([services.nowPlaying, services.player]),
      builder: (context, _) {
        final video = services.nowPlaying.video;
        if (video == null) return const SizedBox.shrink();
        final state = services.player.state;
        final total = state.duration.inMilliseconds;
        final theme = Theme.of(context);
        return Material(
          color: AppTheme.surface,
          child: InkWell(
            onTap: () => openVideo(context, services, video),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (total > 0) LinearProgressIndicator(value: state.position.inMilliseconds / total, minHeight: 2),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: Row(
                    children: [
                      SizedBox(width: 72, child: AspectRatio(aspectRatio: 16 / 9, child: VideoThumbnail(url: video.thumbnailUrl))),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(video.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium),
                            Text(
                              video.channel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(color: AppTheme.muted),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: state.isPlaying ? 'Pausar' : 'Reproducir',
                        icon: Icon(state.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded),
                        onPressed: services.player.hasVideo ? services.player.togglePlayPause : null,
                      ),
                      IconButton(tooltip: 'Cerrar', icon: const Icon(Icons.close_rounded), onPressed: services.nowPlaying.close),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
