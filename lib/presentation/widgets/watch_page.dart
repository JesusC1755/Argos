import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/models/media_info.dart';
import '../../domain/models/video_summary.dart';
import '../app_services.dart';
import 'channel_row.dart';
import 'download_sheet.dart';
import 'download_status_card.dart';
import 'quality_sheet.dart';
import 'share_sheet.dart';

/// Lo que va debajo del video cuando se ve en grande: título, canal con su botón
/// Suscribirse, calidad, botón de descarga y su progreso. [bottomPadding] deja libre el hueco de los botones del sistema.
class WatchPage extends StatelessWidget {
  final AppServices services;
  final VideoSummary video;
  final ValueChanged<String> onOpenChannel;
  final double bottomPadding;

  const WatchPage({
    super.key,
    required this.services,
    required this.video,
    required this.onOpenChannel,
    this.bottomPadding = 0,
  });

  @override
  Widget build(BuildContext context) {
    final player = services.player;
    final downloads = services.downloads;
    return ListenableBuilder(
      listenable: Listenable.merge([player, downloads, services.videoDetails, services.subscriptions]),
      builder: (context, _) {
        final info = downloads.info;
        final progress = downloads.progress;
        return ListView(
          padding: EdgeInsets.only(bottom: bottomPadding),
          children: [
            if (player.state.error != null) _PlaybackError(player.state.error!),
            _Details(video: video, info: info),
            _channel(),
            if (downloads.error != null) _ErrorText(downloads.error!, onRetry: services.nowPlaying.retry),
            _actions(context, info),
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

  /// El canal sale de los datos del video; mientras llegan (o si fallan) se muestra el nombre que
  /// ya se conocía y el botón Suscribirse espera.
  Widget _channel() {
    final channel = services.videoDetails.details?.channel;
    final channelId = channel?.id ?? video.channelId;
    return ChannelRow(
      name: channel?.name ?? video.channel,
      avatarUrl: channel?.avatarUrl,
      subscribersText: channel?.subscribersText,
      subscribed: channel == null ? null : services.subscriptions.isSubscribed(channel.id),
      onOpen: channelId == null ? null : () => onOpenChannel(channelId),
      onToggleSubscription: channel == null ? null : () => services.subscriptions.toggle(channel),
    );
  }

  /// Compartir se puede desde el principio; calidad y descarga esperan al análisis del video.
  Widget _actions(BuildContext context, MediaInfo? info) {
    final player = services.player;
    final downloads = services.downloads;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        children: [
          if (info != null) ...[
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
            FilledButton.icon(
              icon: const Icon(Icons.download_rounded),
              label: const Text('Descargar'),
              onPressed: downloads.isDownloading
                  ? null
                  : () => showDownloadSheet(context, info: info, onSelected: downloads.start),
            ),
          ],
          OutlinedButton.icon(
            icon: const Icon(Icons.share_rounded),
            label: const Text('Compartir'),
            onPressed: () => showShareSheet(
              context,
              share: services.share,
              link: video.shareUrl,
              subject: info?.title ?? video.title,
            ),
          ),
        ],
      ),
    );
  }
}

class _PlaybackError extends StatelessWidget {
  final String message;

  const _PlaybackError(this.message);

  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.all(8), child: Text(message, style: TextStyle(color: Theme.of(context).colorScheme.error)));
}

class _Details extends StatelessWidget {
  final VideoSummary video;
  final MediaInfo? info;

  const _Details({required this.video, required this.info});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final details = [video.viewsText, video.publishedText].whereType<String>().where((s) => s.isNotEmpty);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(info?.title ?? video.title, style: theme.textTheme.titleMedium),
          if (details.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(details.join(' · '), style: theme.textTheme.bodySmall?.copyWith(color: AppTheme.muted)),
          ],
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
