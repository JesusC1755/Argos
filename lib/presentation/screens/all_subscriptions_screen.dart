import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../app_services.dart';
import '../navigation.dart';

/// Todos los canales a los que se está suscrito, con la opción de anular cada suscripción.
class AllSubscriptionsScreen extends StatelessWidget {
  final AppServices services;

  const AllSubscriptionsScreen({super.key, required this.services});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Todas las suscripciones')),
      body: ListenableBuilder(
        listenable: services.subscriptions,
        builder: (context, _) {
          final channels = services.subscriptions.channels;
          if (channels.isEmpty) {
            return const Center(child: Text('Aún no tienes suscripciones'));
          }
          return ListView(
            children: [
              for (final channel in channels)
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppTheme.surface,
                    backgroundImage: channel.avatarUrl == null ? null : NetworkImage(channel.avatarUrl!),
                  ),
                  title: Text(channel.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: PopupMenuButton<void>(
                    itemBuilder: (_) => [
                      PopupMenuItem<void>(
                        onTap: () => services.subscriptions.unsubscribe(channel.id),
                        child: const Text('Anular suscripción'),
                      ),
                    ],
                  ),
                  onTap: () => openChannel(context, services, channel.id),
                ),
            ],
          );
        },
      ),
    );
  }
}
