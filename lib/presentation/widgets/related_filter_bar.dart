import 'package:flutter/material.dart';

import '../controllers/related_videos_controller.dart';

/// Fila de chips para filtrar los videos relacionados: Todos, De tus suscripciones y De «canal».
class RelatedFilterBar extends StatelessWidget {
  final List<RelatedFilter> filters;
  final RelatedFilter selected;

  /// Nombre del canal del video, para el chip «De canal».
  final String? channelName;
  final ValueChanged<RelatedFilter> onSelected;

  const RelatedFilterBar({
    super.key,
    required this.filters,
    required this.selected,
    required this.channelName,
    required this.onSelected,
  });

  String _label(RelatedFilter filter) => switch (filter) {
        RelatedFilter.all => 'Todos',
        RelatedFilter.subscribed => 'De tus suscripciones',
        RelatedFilter.sameChannel => 'De ${channelName ?? 'este canal'}',
      };

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          for (final filter in filters)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 200),
                  child: Text(_label(filter), maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                selected: selected == filter,
                onSelected: (_) => onSelected(filter),
              ),
            ),
        ],
      ),
    );
  }
}
