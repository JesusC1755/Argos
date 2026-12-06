import 'package:flutter/material.dart';

import '../../domain/models/media_info.dart';
import '../../domain/models/video_summary.dart';
import '../app_services.dart';
import 'channel_row.dart';
import 'comments_card.dart';
import 'comments_sheet.dart';
import 'download_sheet.dart';
import 'description_sheet.dart';
import 'quality_sheet.dart';
import 'related_videos_slivers.dart';
import 'share_sheet.dart';
import 'video_title_header.dart';

/// Lo que va debajo del video cuando se ve en grande: título, canal con su botón
/// Suscribirse, calidad, botón de descarga y su progreso, y debajo los videos relacionados, que
/// cargan más al llegar al final. [bottomPadding] deja libre el hueco de los botones del sistema.
class WatchPage extends StatefulWidget {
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
  State<WatchPage> createState() => _WatchPageState();
}

class _WatchPageState extends State<WatchPage> {
  /// Se piden más relacionados al quedar menos que esto por recorrer.
  static const double _loadMoreDistance = 600;

  final ScrollController _scroll = ScrollController();

  AppServices get services => widget.services;
  VideoSummary get video => widget.video;
  ValueChanged<String> get onOpenChannel => widget.onOpenChannel;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < _loadMoreDistance) services.related.loadMore();
    });
  }

  /// Al pasar a otro video se vuelve arriba, donde está su título.
  @override
  void didUpdateWidget(WatchPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.video.id != video.id && _scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final player = services.player;
    final downloads = services.downloads;
    return ListenableBuilder(
      listenable: Listenable.merge([
        player,
        downloads,
        services.videoDetails,
        services.subscriptions,
        services.related,
        services.comments,
        services.watchHistory,
      ]),
      builder: (context, _) {
        final info = downloads.info;
        return CustomScrollView(
          controller: _scroll,
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (player.state.error != null) _PlaybackError(player.state.error!),
                  _title(context, info),
                  _channel(),
                  if (downloads.error != null) _ErrorText(downloads.error!, onRetry: services.nowPlaying.retry),
                  _actions(context, info),
                  if (services.comments.isVisible) _comments(context),
                ],
              ),
            ),
            ...relatedVideoSlivers(services),
            SliverToBoxAdapter(child: SizedBox(height: widget.bottomPadding)),
          ],
        );
      },
    );
  }

  /// Tarjeta con el contador y el primer comentario; tocarla abre todos.
  Widget _comments(BuildContext context) {
    final comments = services.comments;
    return CommentsCard(
      countText: comments.countText,
      first: comments.comments.firstOrNull,
      onTap: () {
        comments.ensureLoaded();
        showCommentsSheet(context, comments);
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

  /// Título con vistas y fecha. Si el video tiene descripción, tocarlo la abre, como en YouTube.
  Widget _title(BuildContext context, MediaInfo? info) {
    final title = info?.title ?? video.title;
    final stats = [video.viewsText, video.publishedText].whereType<String>().where((s) => s.isNotEmpty).join(' · ');
    final description = services.videoDetails.details?.description;
    final messenger = ScaffoldMessenger.of(context);
    return VideoTitleHeader(
      title: title,
      stats: stats,
      onTap: description == null
          ? null
          : () => showDescriptionSheet(
                context,
                title: title,
                description: description,
                onSeek: services.player.seekTo,
                onOpenLink: (url) async {
                  if (!await services.links.open(url)) {
                    messenger.showSnackBar(const SnackBar(content: Text('No se pudo abrir el enlace')));
                  }
                },
                onOpenChannel: onOpenChannel,
              ),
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
