import 'package:flutter/material.dart';

import '../../domain/models/subtitle.dart';

/// Hoja inferior para elegir el idioma de los subtítulos o quitarlos. [selected] es la pista que
/// se está viendo; null si están quitados. Los idiomas que traduce YouTube van en su propia sección.
Future<void> showSubtitlesSheet(
  BuildContext context, {
  required List<SubtitleTrack> tracks,
  required SubtitleTrack? selected,
  required ValueChanged<SubtitleTrack?> onSelected,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) {
      final check = Icon(Icons.check_rounded, color: Theme.of(context).colorScheme.primary);

      final own = tracks.where((t) => !t.isTranslation);
      final translations = tracks.where((t) => t.isTranslation);

      Widget option(String label, SubtitleTrack? track) => ListTile(
            title: Text(label),
            trailing: selected == track ? check : null,
            onTap: () {
              Navigator.pop(sheetContext);
              onSelected(track);
            },
          );

      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Subtítulos', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                ),
                option('Desactivados', null),
                for (final track in own) option(track.name, track),
                if (translations.isNotEmpty) ...[
                  const Divider(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Traducir automáticamente', style: Theme.of(context).textTheme.labelLarge),
                    ),
                  ),
                  for (final track in translations) option(track.name, track),
                ],
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      );
    },
  );
}
