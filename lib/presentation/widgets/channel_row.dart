import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// El canal del video: avatar, nombre, suscriptores y el botón Suscribirse. Tocar el avatar o el
/// nombre abre el canal. [subscribed] es null mientras no se sabe a qué canal pertenece el video:
/// el botón queda desactivado.
class ChannelRow extends StatelessWidget {
  final String name;
  final String? avatarUrl;
  final String? subscribersText;
  final bool? subscribed;
  final VoidCallback? onOpen;
  final VoidCallback? onToggleSubscription;

  const ChannelRow({
    super.key,
    required this.name,
    this.avatarUrl,
    this.subscribersText,
    this.subscribed,
    this.onOpen,
    this.onToggleSubscription,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final avatarUrl = this.avatarUrl;
    final subscribersText = this.subscribersText;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: onOpen,
              borderRadius: BorderRadius.circular(12),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: AppTheme.surface,
                    backgroundImage: avatarUrl == null ? null : NetworkImage(avatarUrl),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                        if (subscribersText != null)
                          Text(subscribersText, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall?.copyWith(color: AppTheme.muted)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          subscribed == true
              ? OutlinedButton(onPressed: onToggleSubscription, child: const Text('Suscrito'))
              : FilledButton(onPressed: onToggleSubscription, child: const Text('Suscribirse')),
        ],
      ),
    );
  }
}
