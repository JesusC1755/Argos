import 'package:flutter/material.dart';

import '../controllers/update_controller.dart';

/// Versión instalada y búsqueda manual de actualizaciones (sección de Ajustes).
class UpdatesSection extends StatelessWidget {
  final UpdateController updates;

  const UpdatesSection({super.key, required this.updates});

  @override
  Widget build(BuildContext context) {
    final release = updates.release;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          title: Text('Argos ${updates.installedVersion ?? ''}'.trim()),
          subtitle: Text(_statusText()),
          trailing: _action(),
        ),
        if (updates.status == UpdateStatus.downloading)
          Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: LinearProgressIndicator(value: updates.progress)),
        if (release != null && release.notes.isNotEmpty)
          Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 0), child: Text(release.notes, style: Theme.of(context).textTheme.bodySmall)),
      ],
    );
  }

  String _statusText() {
    final release = updates.release;
    return switch (updates.status) {
      UpdateStatus.checking => 'Buscando actualizaciones…',
      UpdateStatus.upToDate => 'Tienes la última versión',
      UpdateStatus.available => 'Hay una versión nueva: ${release?.version}',
      UpdateStatus.downloading => 'Descargando ${release?.version}…',
      UpdateStatus.needsPermission => 'Permite a Argos instalar apps y vuelve a pulsar Actualizar',
      UpdateStatus.installing => 'Esperando a que el sistema instale ${release?.version}',
      UpdateStatus.error => updates.error ?? 'Error desconocido',
      UpdateStatus.idle => 'Toca para buscar actualizaciones',
    };
  }

  Widget _action() {
    if (updates.status == UpdateStatus.checking) {
      return const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2));
    }
    final release = updates.release;
    if (release != null) {
      return FilledButton(
        onPressed: updates.status == UpdateStatus.downloading ? null : updates.update,
        child: Text('Actualizar a ${release.version}'),
      );
    }
    return TextButton(onPressed: updates.check, child: const Text('Buscar'));
  }
}
