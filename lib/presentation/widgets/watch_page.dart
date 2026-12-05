import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../domain/models/media_info.dart';
import '../../domain/models/video_summary.dart';
import '../app_services.dart';
import 'download_sheet.dart';
import 'download_status_card.dart';
import 'quality_sheet.dart';

/// Lo que va debajo del video cuando se ve en grande: barra de posición, título, canal, calidad,
/// botón de descarga y su progreso. [bottomPadding] deja libre el hueco de los botones del sistema.
class WatchPage extends StatelessWidget {
  final AppServices services;
  final VideoSummary video;
  final VoidCallback onChannelTap;
  final double bottomPadding;

  const WatchPage({
    super.key,
    required this.services,
    required this.video,
    required this.onChannelTap,
    this.bottomPadding = 0,
  });

  @override
  Widget build(BuildContext context) {
    final player = services.player;
    final downloads = services.downloads;
    return ListenableBuilder(
      listenable: Listenable.merge([player, downloads]),
      builder: (context, _) {
        final info = downloads.info;
        final progress = downloads.progress;
        return ListView(
          padding: EdgeInsets.only(bottom: bottomPadding),
          children: [
            _Controls(services: services),
            _Details(video: video, info: info, onChannelTap: onChannelTap),
            if (downloads.error != null) _ErrorText(downloads.error!, onRetry: services.nowPlaying.retry),
            if (info != null) _actions(context, info),
            if (progress != null)
              DownloadStatusCard(
                progress: progress,
                onCancel: downloads.cancel,
                onOpenFolder: downloads.openFolder,
                onRetry: downloads.retry,
              ),
          ],
        );
      },
    );
  }

  Widget _actions(BuildContext context, MediaInfo info) {
    final player = services.player;
    final downloads = services.downloads;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          OutlinedButton.icon(
            icon: const Icon(Icons.high_quality_rounded),
            label: Text(player.quality?.label ?? 'Calidad'),
            onPressed: () => showQualitySheet(
              context,
              options: info.videoOptions,
              current: player.quality,
              onSelected: (option) => player.play(info, option),
            ),
          ),
          const SizedBox(width: 12),
          FilledButton.icon(
            icon: const Icon(Icons.download_rounded),
            label: const Text('Descargar'),
            onPressed: downloads.isDownloading
                ? null
                : () => showDownloadSheet(context, info: info, onSelected: downloads.start),
          ),
        ],
      ),
    );
  }
}

/// Error de reproducción, barra de posición y play/pausa.
class _Controls extends StatelessWidget {
  final AppServices services;

  const _Controls({required this.services});

  @override
  Widget build(BuildContext context) {
    final player = services.player;
    final state = player.state;
    final max = state.duration.inMilliseconds.toDouble();
    return Column(
      children: [
        if (state.error != null)
          Padding(padding: const EdgeInsets.all(8), child: Text(state.error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
        Slider(
          value: state.position.inMilliseconds.toDouble().clamp(0, max > 0 ? max : 1),
          max: max > 0 ? max : 1,
          onChanged: max > 0 ? (v) => player.seekTo(Duration(milliseconds: v.round())) : null,
        ),
        Row(
          children: [
            IconButton(
              icon: Icon(state.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded),
              onPressed: player.hasVideo ? player.togglePlayPause : null,
            ),
            Text(
              '${Formatters.formatDuration(state.position.inSeconds)} / ${Formatters.formatDuration(state.duration.inSeconds)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ],
    );
  }
}

class _Details extends StatelessWidget {
  final VideoSummary video;
  final MediaInfo? info;
  final VoidCallback onChannelTap;

  const _Details({required this.video, required this.info, required this.onChannelTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final details = [video.viewsText, video.publishedText].whereType<String>().where((s) => s.isNotEmpty);
    final channelStyle = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.secondary, fontWeight: FontWeight.w600);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(info?.title ?? video.title, style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          InkWell(
            onTap: video.channelId == null ? null : onChannelTap,
            child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text(video.channel, style: channelStyle)),
          ),
          if (details.isNotEmpty) Text(details.join(' · '), style: theme.textTheme.bodySmall?.copyWith(color: AppTheme.muted)),
        ],
      ),
    );
  }
}

class _ErrorText extends StatelessWidget {
  final String text;
  final VoidCallback onRetry;

  const _ErrorText(this.text, {required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          Text(text, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          TextButton(onPressed: onRetry, child: const Text('Reintentar')),
        ],
      ),
    );
  }
}
