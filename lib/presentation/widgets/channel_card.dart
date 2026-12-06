import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/models/channel_info.dart';

/// El canal que sale arriba al buscar un artista o creador: avatar grande, nombre, handle,
/// suscriptores y videos, y dos botones: Suscribirse (o Suscrito) y Ver canal.
class ChannelCard extends StatelessWidget {
  final ChannelInfo channel;
  final bool subscribed;
  final VoidCallback onToggleSubscription;
  final VoidCallback onOpen;

  const ChannelCard({
    super.key,
    required this.channel,
    required this.subscribed,
    required this.onToggleSubscription,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final avatarUrl = channel.avatarUrl;
    final stats = [channel.subscribersText, channel.videoCountText].whereType<String>().where((s) => s.isNotEmpty).join(' · ');
    final muted = theme.textTheme.bodySmall?.copyWith(color: AppTheme.muted);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: onOpen,
            borderRadius: BorderRadius.circular(12),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 36,
                  backgroundColor: AppTheme.surface,
                  backgroundImage: avatarUrl == null ? null : NetworkImage(avatarUrl),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(channel.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                      if (channel.handle != null) Text(channel.handle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: muted),
                      if (stats.isNotEmpty) Text(stats, maxLines: 2, overflow: TextOverflow.ellipsis, style: muted),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              subscribed
                  ? OutlinedButton(onPressed: onToggleSubscription, child: const Text('Suscrito'))
                  : FilledButton(onPressed: onToggleSubscription, child: const Text('Suscribirse')),
              const SizedBox(width: 8),
              OutlinedButton(onPressed: onOpen, child: const Text('Ver canal')),
            ],
          ),
        ],
      ),
    );
  }
}
