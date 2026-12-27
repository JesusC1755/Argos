import 'package:flutter/material.dart';

import '../app_services.dart';
import '../controllers/subscriptions_view_controller.dart';
import '../navigation.dart';
import '../widgets/channel_strip.dart';
import '../widgets/feed_video_list.dart';
import '../widgets/filter_chip_bar.dart';
import '../widgets/video_tile.dart';

/// Suscripciones: la fila de canales (con punto azul si tienen novedades), unos filtros y los
/// videos de los canales suscritos. Tocar un canal filtra la lista y «Canales» abre la lista completa.
class SubscriptionsTab extends StatefulWidget {
  final AppServices services;

  const SubscriptionsTab({super.key, required this.services});

  @override
  State<SubscriptionsTab> createState() => _SubscriptionsTabState();
}

class _SubscriptionsTabState extends State<SubscriptionsTab> {
  static const Map<SubscriptionsFilter, String> _filterLabels = {
    SubscriptionsFilter.all: 'Todos',
    SubscriptionsFilter.today: 'Hoy',
    SubscriptionsFilter.unwatched: 'No vistos',
    SubscriptionsFilter.resume: 'Seguir viendo',
  };

  AppServices get _services => widget.services;

  late final SubscriptionsViewController _view = SubscriptionsViewController(
    feed: _services.feed,
    subscriptions: _services.subscriptions,
    history: _services.watchHistory,
    newVideos: _services.newVideos,
  );

  @override
  void dispose() {
    _view.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Suscripciones')),
      body: ListenableBuilder(
        listenable: Listenable.merge([_view, _services.feed, _services.subscriptions, _services.watchHistory, _services.newVideos]),
        builder: (context, _) {
          if (!_services.subscriptions.isLoaded) {
            return const SingleChildScrollView(child: VideoListSkeleton(inset: true));
          }
          if (_services.subscriptions.channels.isEmpty) {
            return const Center(child: Text('Aún no tienes suscripciones'));
          }
          return FeedVideoList(
            services: _services,
            videos: _view.videos,
            header: _header(context),
            emptyText: 'No hay videos con este filtro',
            insetVideoTiles: true,
          );
        },
      ),
    );
  }

  Widget _header(BuildContext context) {
    final channels = _services.subscriptions.channels;
    final selectedId = _view.selectedChannelId;
    final selected = channels.where((c) => c.id == selectedId).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ChannelStrip(
          channels: channels,
          selectedId: selectedId,
          hasNew: _services.newVideos.hasNew,
          onSelected: (channel) => _view.toggleChannel(channel.id),
          onShowAll: () => openAllSubscriptions(context, _services),
        ),
        if (selected != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 12, end: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(selected.name, style: Theme.of(context).textTheme.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                TextButton.icon(
                  onPressed: () => openChannel(context, _services, selected.id),
                  icon: const Icon(Icons.chevron_right_rounded, size: 18),
                  iconAlignment: IconAlignment.end,
                  label: const Text('Ver canal'),
                ),
              ],
            ),
          ),
        FilterChipBar<SubscriptionsFilter>(
          options: _filterLabels.keys.toList(),
          selected: _view.filter,
          label: (filter) => _filterLabels[filter]!,
          onSelected: _view.setFilter,
          useFeedStyle: true,
        ),
        const SizedBox(height: 6),
      ],
    );
  }
}
