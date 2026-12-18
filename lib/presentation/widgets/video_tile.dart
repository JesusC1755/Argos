import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../domain/models/video_summary.dart';

/// Un video de una lista: miniatura con la duración, título y "canal · vistas · publicado".
/// [progress] (0 a 1) dibuja una barra con lo que ya se vio; [trailing] va a la derecha del título.
/// [inset] añade el margen y las esquinas redondeadas de las listas de recomendaciones.
class VideoTile extends StatelessWidget {
  final VideoSummary video;
  final VoidCallback onTap;
  final double? progress;
  final Widget? trailing;
  final bool inset;

  const VideoTile({super.key, required this.video, required this.onTap, this.progress, this.trailing, this.inset = false});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final views = inset ? Formatters.compactViewCount(video.viewsText) : video.viewsText;
    final details = [video.channel, views, video.publishedText].whereType<String>().where((s) => s.isNotEmpty);
    final progress = this.progress;
    final trailing = this.trailing;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: inset ? const EdgeInsets.fromLTRB(12, 0, 12, 20) : const EdgeInsets.only(bottom: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(inset ? 12 : 0),
              clipBehavior: inset ? Clip.antiAlias : Clip.none,
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    VideoThumbnail(url: video.thumbnailUrl),
                    Positioned(
                      right: 8,
                      bottom: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(6)),
                        child: Text(
                          Formatters.formatDuration(video.duration.inSeconds),
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white),
                        ),
                      ),
                    ),
                    if (progress != null && progress > 0)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: LinearProgressIndicator(value: progress, minHeight: 3, backgroundColor: Colors.black54),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: inset ? const EdgeInsets.only(top: 8) : const EdgeInsets.fromLTRB(14, 10, 6, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(video.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium),
                        const SizedBox(height: 4),
                        Text(
                          details.join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(color: AppTheme.muted, fontSize: inset ? 13 : null),
                        ),
                      ],
                    ),
                  ),
                  if (trailing != null) trailing,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Miniatura de un video; un recuadro oscuro mientras carga o si falla.
class VideoThumbnail extends StatelessWidget {
  final String? url;

  const VideoThumbnail({super.key, required this.url});

  @override
  Widget build(BuildContext context) {
    const placeholder = ColoredBox(color: AppTheme.surface);
    final url = this.url;
    if (url == null) return placeholder;
    return Image.network(url, fit: BoxFit.cover, errorBuilder: (_, __, ___) => placeholder);
  }
}
