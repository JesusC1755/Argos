import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';

import '../controllers/update_controller.dart';

class UpdateNotesDialog extends StatelessWidget {
  static final _heading = RegExp(r'^ {0,3}(#{1,6})[ \t]+(.+?)(?:[ \t]+#+)?[ \t]*$');
  static final _fence = RegExp(r'^ {0,3}((?:`{3,})|~{3,})(.*)$');
  static const _packageSections = {
    'instalación',
    'instalacion',
    'archivos',
    'descargas',
    'comprobar los archivos',
    'installation',
    'files',
    'assets',
    'downloads',
    'checksums',
  };

  final UpdateController updates;

  const UpdateNotesDialog({super.key, required this.updates});

  /// Conserva el Markdown y omite las secciones con instrucciones de distribución del release.
  static String _highlights(String markdown) {
    final visible = StringBuffer();
    String? openFence;
    int? hiddenLevel;
    for (final line in const LineSplitter().convert(markdown)) {
      final fence = _fence.firstMatch(line);
      if (fence != null) {
        final marker = fence[1]!;
        if (openFence == null) {
          openFence = marker;
        } else if (marker.startsWith(openFence) && fence[2]!.trim().isEmpty) {
          openFence = null;
        }
      } else if (openFence == null) {
        final heading = _heading.firstMatch(line);
        if (heading != null) {
          final level = heading[1]!.length;
          if (hiddenLevel == null || level <= hiddenLevel) {
            final title = heading[2]!.trim().replaceFirst(RegExp(r':$'), '').trim().toLowerCase();
            hiddenLevel = _packageSections.contains(title) ? level : null;
          }
        }
      }
      if (hiddenLevel == null) visible.writeln(line);
    }
    return visible.toString().trim();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: updates,
      builder: (context, _) {
        final release = updates.latestRelease;
        final highlights = _highlights(release?.notes ?? '');
        final error = release == null && updates.status == UpdateStatus.error ? updates.error : null;
        return AlertDialog(
          title: const Text('Novedades'),
          scrollable: true,
          insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          content: SizedBox(
            width: 460,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (release != null) ...[
                  Text('Versión ${release.version}', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 12),
                ],
                if (highlights.isNotEmpty)
                  SelectionArea(
                    child: MarkdownBody(
                      data: highlights,
                      fitContent: false,
                      imageBuilder: (_, title, alt) => Text(alt ?? title ?? ''),
                      styleSheet: MarkdownStyleSheet.fromTheme(theme).copyWith(
                        p: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
                        a: theme.textTheme.bodyMedium,
                        tableBody: theme.textTheme.bodySmall,
                      ),
                    ),
                  )
                else if (release == null && updates.status == UpdateStatus.checking)
                  const LinearProgressIndicator(semanticsLabel: 'Cargando novedades')
                else
                  Text(error ?? 'Las novedades aparecerán aquí cuando haya notas publicadas en GitHub.'),
              ],
            ),
          ),
          actions: [
            if (error != null) TextButton(onPressed: updates.check, child: const Text('Reintentar')),
            TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cerrar')),
          ],
        );
      },
    );
  }
}
