import 'package:flutter/material.dart';

import '../app_services.dart';
import '../controllers/home_feed_controller.dart';
import '../navigation.dart';
import '../widgets/feed_video_list.dart';
import '../widgets/filter_chip_bar.dart';
import '../widgets/video_tile.dart';

/// Inicio: videos variados según lo que se sigue, se ve y se busca, con una fila de filtros arriba
/// y el acceso a la búsqueda.
class FeedTab extends StatelessWidget {
  final AppServices services;

  const FeedTab({super.key, required this.services});

  HomeFeedController get _home => services.home;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Image.asset(
          'assets/images/argos_logo.png',
          width: 104,
          height: 34,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
          semanticLabel: 'Argos',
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
        listenable: Listenable.merge([
          _home,
          services.feed,
          services.subscriptions,
          services.watchHistory,
          services.searchHistory,
        ]),
        builder: (context, _) => _body(),
      ),
    );
  }

  Widget _body() {
    if (!services.subscriptions.isLoaded) {
      return const SingleChildScrollView(child: VideoListSkeleton(inset: true));
    }
    final filter = _home.filter;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: FilterChipBar<HomeFilter>(
            options: _home.filters,
            selected: filter,
            label: _label,
            onSelected: _home.select,
            useFeedStyle: true,
          ),
        ),
        Expanded(
          child: FeedVideoList(
            services: services,
            videos: _home.items,
            emptyText: _emptyText(filter),
            onRefresh: _home.refresh,
            isLoading: _home.isLoading,
            showFailedChannels: filter == HomeFilter.subscriptions,
            insetVideoTiles: true,
          ),
        ),
      ],
    );
  }

  static String _label(HomeFilter filter) => switch (filter.kind) {
        HomeFilterKind.all => 'Todos',
        HomeFilterKind.subscriptions => 'Suscripciones',
        HomeFilterKind.resume => 'Seguir viendo',
        HomeFilterKind.topic => filter.topic!.label,
      };

  String _emptyText(HomeFilter filter) => switch (filter.kind) {
        HomeFilterKind.all => _home.error ?? 'No hay videos que mostrar. Desliza hacia abajo para actualizar.',
        HomeFilterKind.subscriptions => 'Tus suscripciones aún no tienen videos',
        HomeFilterKind.resume => 'No tienes videos a medias',
        HomeFilterKind.topic => _home.error ?? 'Aún no hay videos de este tema',
      };
}
