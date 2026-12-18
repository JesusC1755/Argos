import 'package:flutter/material.dart';

import '../app_services.dart';
import '../controllers/home_feed_controller.dart';
import '../navigation.dart';
import '../widgets/feed_video_list.dart';
import '../widgets/filter_chip_bar.dart';

/// Inicio: videos variados según lo que se sigue, se ve y se busca, con una fila de filtros arriba
/// y el acceso a la búsqueda.
class FeedTab extends StatefulWidget {
  final AppServices services;

  const FeedTab({super.key, required this.services});

  @override
  State<FeedTab> createState() => _FeedTabState();
}

class _FeedTabState extends State<FeedTab> with WidgetsBindingObserver {
  AppServices get _services => widget.services;
  HomeFeedController get _home => _services.home;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Al volver a la app después de un rato, el Inicio se renueva si ya caducó.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _home.refreshIfStale();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset('assets/images/argos_logo.png', width: 32, height: 32, filterQuality: FilterQuality.medium),
            const SizedBox(width: 10),
            const Text('Argos'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Buscar',
            icon: const Icon(Icons.search_rounded),
            onPressed: () => openSearch(context, _services),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([
          _home,
          _services.feed,
          _services.subscriptions,
          _services.watchHistory,
          _services.searchHistory,
        ]),
        builder: (context, _) => _body(context),
      ),
    );
  }

  Widget _body(BuildContext context) {
    if (!_services.subscriptions.isLoaded) return const SizedBox.shrink();
    final filter = _home.filter;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: ChipTheme(
            data: ChipTheme.of(context).copyWith(
              backgroundColor: colors.surface,
              secondarySelectedColor: Color.alphaBlend(colors.primary.withValues(alpha: 0.20), colors.surface),
              labelStyle: theme.textTheme.labelMedium?.copyWith(color: colors.onSurface),
              checkmarkColor: colors.primary,
              side: BorderSide(color: colors.outlineVariant),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            ),
            child: FilterChipBar<HomeFilter>(
              options: _home.filters,
              selected: filter,
              label: _label,
              onSelected: _home.select,
            ),
          ),
        ),
        Expanded(
          child: FeedVideoList(
            services: _services,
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
