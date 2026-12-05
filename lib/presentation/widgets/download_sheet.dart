import 'package:flutter/material.dart';

import '../../core/utils/formatters.dart';
import '../../domain/models/media_info.dart';
import '../../domain/models/stream_option.dart';

/// Hoja inferior del botón de descarga: calidades de video y formatos de audio con su peso.
Future<void> showDownloadSheet(
  BuildContext context, {
  required MediaInfo info,
  required ValueChanged<StreamOption> onSelected,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Descargar', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            ),
            _Section(title: 'Video (MP4)', icon: Icons.videocam_rounded, options: info.videoOptions, sheetContext: sheetContext, onSelected: onSelected),
            _Section(title: 'Solo audio', icon: Icons.music_note_rounded, options: info.audioOptions, sheetContext: sheetContext, onSelected: onSelected),
            const SizedBox(height: 8),
          ],
        ),
      ),
    ),
  );
}

class _Section extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<StreamOption> options;
  final BuildContext sheetContext;
  final ValueChanged<StreamOption> onSelected;

  const _Section({
    required this.title,
    required this.icon,
    required this.options,
    required this.sheetContext,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final secondary = Theme.of(context).colorScheme.secondary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Text(title.toUpperCase(), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.2, color: secondary)),
        ),
        for (final option in options)
          ListTile(
            leading: Icon(icon),
            title: Text(option.label),
            subtitle: _subtitle(option),
            trailing: const Icon(Icons.download_rounded),
            onTap: () {
              Navigator.pop(sheetContext);
              onSelected(option);
            },
          ),
      ],
    );
  }

  Widget? _subtitle(StreamOption option) {
    final size = Formatters.formatSize(option.filesize, approx: option.filesizeIsApprox);
    final text = [option.note, size].whereType<String>().join(' · ');
    return text.isEmpty ? null : Text(text);
  }
}
