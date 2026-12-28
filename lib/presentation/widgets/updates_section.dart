import 'package:flutter/material.dart';

import '../controllers/update_controller.dart';
import 'update_notes_dialog.dart';

/// Versión instalada, novedades y búsqueda manual de actualizaciones.
class UpdatesSection extends StatelessWidget {
  static const _notesAccent = Color(0xFFFFCB6B);
  static const _searchAccent = Color(0xFFDAB5FF);
  static const _actionPadding = EdgeInsets.symmetric(horizontal: 10);

  final UpdateController updates;

  const UpdatesSection({super.key, required this.updates});

  void _openNotes(BuildContext context) {
    if (updates.latestRelease == null && (updates.status == UpdateStatus.idle || updates.status == UpdateStatus.error)) {
      updates.check();
    }
    showDialog<void>(context: context, builder: (_) => UpdateNotesDialog(updates: updates));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: updates,
      builder: (context, _) {
        final installed = updates.installedVersion;
        final latest = updates.release?.version;
        final progress = updates.progress;
        final message = switch (updates.status) {
          UpdateStatus.idle => 'Consulta las versiones publicadas en GitHub.',
          UpdateStatus.checking => 'Buscando actualizaciones…',
          UpdateStatus.upToDate => 'Ya tienes la última versión disponible.',
          UpdateStatus.available => 'Versión $latest disponible.',
          UpdateStatus.incompatible => 'La versión $latest no incluye un APK compatible con este teléfono.',
          UpdateStatus.downloading => switch (progress) {
              null => 'Preparando la actualización…',
              < 1 => 'Descargando $latest (${(progress * 100).round()} %)…',
              _ => 'Verificando el APK…',
            },
          UpdateStatus.needsPermission => 'Permite instalar apps desde Argos y vuelve a tocar Instalar.',
          UpdateStatus.installing => 'APK listo para instalar.',
          UpdateStatus.error => updates.error ?? 'No se pudo completar la actualización.',
        };
        return Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (installed != null) ...[
                          Text(
                            'Versión instalada $installed',
                            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 4),
                        ],
                        Text(message, style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.outlined(
                    tooltip: 'Ver novedades',
                    iconSize: 18,
                    icon: const Icon(Icons.priority_high_rounded),
                    style: IconButton.styleFrom(
                      foregroundColor: _notesAccent,
                      backgroundColor: _notesAccent.withValues(alpha: 0.15),
                      side: BorderSide(color: _notesAccent.withValues(alpha: 0.55)),
                    ),
                    onPressed: () => _openNotes(context),
                  ),
                ],
              ),
              if (updates.isBusy) ...[
                const SizedBox(height: 12),
                LinearProgressIndicator(value: progress),
              ] else
                Row(
                  children: [
                    Flexible(
                      flex: 7,
                      child: TextButton(
                        onPressed: updates.check,
                        style: TextButton.styleFrom(
                          foregroundColor: _searchAccent,
                          backgroundColor: _searchAccent.withValues(alpha: 0.10),
                          textStyle: const TextStyle(fontWeight: FontWeight.w600),
                          padding: _actionPadding,
                        ),
                        child: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('Buscar actualizaciones', maxLines: 1),
                        ),
                      ),
                    ),
                    if (updates.hasUpdate) ...[
                      const SizedBox(width: 6),
                      Flexible(
                        flex: 4,
                        child: FilledButton(
                          onPressed: updates.update,
                          style: FilledButton.styleFrom(padding: _actionPadding),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(updates.canReopenInstaller ? 'Instalar' : 'Actualizar', maxLines: 1),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
            ],
          ),
        );
      },
    );
  }
}
