import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/models/channel_info.dart';
import '../app_services.dart';
import '../controllers/channel_controller.dart';
import '../widgets/paged_video_list.dart';

/// Un canal: su cabecera con el botón de suscripción y sus videos.
class ChannelScreen extends StatefulWidget {
  final AppServices services;
  final String channelId;

  const ChannelScreen({super.key, required this.services, required this.channelId});

  @override
  State<ChannelScreen> createState() => _ChannelScreenState();
}

class _ChannelScreenState extends State<ChannelScreen> {
  late final ChannelController _channel = ChannelController(engine: widget.services.channels, channelId: widget.channelId)
    ..load();

  @override
  void dispose() {
    _channel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final subscriptions = widget.services.subscriptions;
    return ListenableBuilder(
      listenable: Listenable.merge([_channel, subscriptions]),
      builder: (context, _) {
        final info = _channel.info;
        return Scaffold(
          appBar: AppBar(title: Text(info?.name ?? '')),
          body: PagedVideoList(
            services: widget.services,
            controller: _channel,
            emptyText: 'Este canal no tiene videos',
            onRetry: _channel.load,
            header: info == null
                ? null
                : _Header(info: info, subscribed: subscriptions.isSubscribed(info.id), onToggle: () => subscriptions.toggle(info)),
          ),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  final ChannelInfo info;
  final bool subscribed;
  final VoidCallback onToggle;

  const _Header({required this.info, required this.subscribed, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final details = [info.handle, info.subscribersText].whereType<String>();
    final avatar = info.avatarUrl;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          CircleAvatar(radius: 32, backgroundColor: AppTheme.surface, backgroundImage: avatar == null ? null : NetworkImage(avatar)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(info.name, style: theme.textTheme.titleLarge),
                if (details.isNotEmpty)
                  Text(details.join(' · '), style: theme.textTheme.bodySmall?.copyWith(color: AppTheme.muted)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          subscribed
              ? OutlinedButton(onPressed: onToggle, child: const Text('Suscrito'))
              : FilledButton(onPressed: onToggle, child: const Text('Suscribirse')),
        ],
      ),
    );
  }
}
