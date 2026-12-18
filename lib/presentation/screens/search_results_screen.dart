import 'package:flutter/material.dart';

import '../app_services.dart';
import '../controllers/search_results_controller.dart';
import '../navigation.dart';
import '../widgets/channel_card.dart';
import '../widgets/paged_video_list.dart';
import '../widgets/search_field.dart';

/// Resultados de una búsqueda; al llegar al final de la lista carga más.
class SearchResultsScreen extends StatefulWidget {
  final AppServices services;
  final String query;

  const SearchResultsScreen({super.key, required this.services, required this.query});

  @override
  State<SearchResultsScreen> createState() => _SearchResultsScreenState();
}

class _SearchResultsScreenState extends State<SearchResultsScreen> {
  late final SearchResultsController _results = SearchResultsController(engine: widget.services.search, channels: widget.services.channels)
    ..search(widget.query);
  late final TextEditingController _query = TextEditingController(text: widget.query);

  @override
  void dispose() {
    _query.dispose();
    _results.dispose();
    super.dispose();
  }

  /// Tocar el campo abre la búsqueda con sus sugerencias; lo que se elija se busca aquí mismo. La X
  /// la abre vacía, sin cambiar los resultados hasta que se elija algo.
  Future<void> _edit({String? initial}) async {
    final picked = await pickSearchQuery(context, widget.services, initial ?? _results.query);
    if (picked == null) return;
    _query.text = picked;
    await _results.search(picked);
  }

  /// El canal destacado de la búsqueda, si YouTube puso uno al principio.
  Widget? _channelCard(BuildContext context) {
    final channel = _results.featuredChannel;
    if (channel == null) return null;
    final services = widget.services;
    return ChannelCard(
      channel: channel,
      subscribed: services.subscriptions.isSubscribed(channel.id),
      onToggleSubscription: () => services.subscriptions.toggle(channel),
      onOpen: () => openChannel(context, services, channel.id),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: SearchField(controller: _query, onTap: _edit, onClear: () => _edit(initial: ''))),
      body: ListenableBuilder(
        listenable: Listenable.merge([_results, widget.services.subscriptions]),
        builder: (context, _) => PagedVideoList(
          services: widget.services,
          controller: _results,
          header: _channelCard(context),
          emptyText: 'Sin resultados para "${_results.query}"',
          onRetry: () => _results.search(_results.query),
          insetVideoTiles: true,
        ),
      ),
    );
  }
}
