import 'package:flutter/material.dart';

import '../app_services.dart';
import '../navigation.dart';
import '../widgets/confirm_history_deletion.dart';
import '../widgets/search_field.dart';
import '../widgets/video_tile.dart';

/// Videos vistos, el más reciente primero, con lo que se llevaba visto de cada uno.
class HistoryTab extends StatefulWidget {
  final AppServices services;

  const HistoryTab({super.key, required this.services});

  @override
  State<HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<HistoryTab> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _clearHistory() async {
    final history = widget.services.watchHistory;
    final confirmed = await confirmHistoryDeletion(
      context,
      title: '¿Seguro que deseas borrar todo el historial?',
      description: 'Se eliminarán todos los videos vistos y su progreso. No se puede deshacer.',
      actionLabel: 'Borrar historial',
    );
    if (!mounted || !confirmed) return;
    FocusScope.of(context).unfocus();
    _query.clear();
    await history.clear();
  }

  @override
  Widget build(BuildContext context) {
    final services = widget.services;
    final history = services.watchHistory;
    return ListenableBuilder(
      listenable: Listenable.merge([history, _query]),
      builder: (context, _) {
        final entries = history.entries;
        final query = _query.text.trim().toLowerCase();
        final matches = query.isEmpty
            ? entries
            : entries.where((entry) {
                final video = entry.video;
                return video.title.toLowerCase().contains(query) || video.channel.toLowerCase().contains(query);
              }).toList();
        final emptyText = entries.isEmpty
            ? (history.paused ? 'El historial está en pausa' : 'Aún no has visto videos')
            : 'No se encontraron videos en el historial.';

        return Scaffold(
          appBar: AppBar(
            title: const Text('Historial'),
            actions: [
              if (entries.isNotEmpty) TextButton(onPressed: _clearHistory, child: const Text('Borrar todo')),
            ],
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                child: SearchField(controller: _query, hintText: 'Buscar en el historial'),
              ),
              if (!history.isLoaded && entries.isEmpty)
                const Expanded(child: SingleChildScrollView(child: VideoListSkeleton()))
              else
                Expanded(
                  child: matches.isEmpty
                      ? Center(child: Text(emptyText, textAlign: TextAlign.center))
                      : ListView.builder(
                          key: ValueKey(query),
                          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                          itemCount: matches.length,
                          itemBuilder: (context, index) {
                            final entry = matches[index];
                            return VideoTile(
                              video: entry.video,
                              progress: entry.progress,
                              trailing: IconButton(
                                tooltip: 'Quitar del historial',
                                icon: const Icon(Icons.close_rounded),
                                onPressed: () => history.remove(entry.video.id),
                              ),
                              onTap: () => openVideo(services, entry.video),
                            );
                          },
                        ),
                ),
            ],
          ),
        );
      },
    );
  }
}
