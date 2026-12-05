import 'package:flutter/material.dart';

import '../app_services.dart';
import '../navigation.dart';
import '../widgets/video_tile.dart';

/// Videos vistos, el más reciente primero, con lo que se llevaba visto de cada uno.
class HistoryTab extends StatelessWidget {
  final AppServices services;

  const HistoryTab({super.key, required this.services});

  @override
  Widget build(BuildContext context) {
    final history = services.watchHistory;
    return ListenableBuilder(
      listenable: history,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: const Text('Historial'),
          actions: [
            if (history.entries.isNotEmpty) TextButton(onPressed: history.clear, child: const Text('Borrar todo')),
          ],
        ),
        body: history.entries.isEmpty
            ? Center(child: Text(history.paused ? 'El historial está en pausa' : 'Aún no has visto videos'))
            : ListView.builder(
                itemCount: history.entries.length,
                itemBuilder: (context, index) {
                  final entry = history.entries[index];
                  return VideoTile(
                    video: entry.video,
                    progress: entry.progress,
                    trailing: IconButton(
                      tooltip: 'Quitar del historial',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => history.remove(entry.video.id),
                    ),
                    onTap: () => openVideo(context, services, entry.video),
                  );
                },
              ),
      ),
    );
  }
}
