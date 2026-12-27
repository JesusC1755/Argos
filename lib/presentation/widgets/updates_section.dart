import 'package:flutter/material.dart';

import '../controllers/update_controller.dart';

/// Versión instalada y búsqueda manual de actualizaciones (sección de Ajustes).
class UpdatesSection extends StatelessWidget {
  final UpdateController updates;

  const UpdatesSection({super.key, required this.updates});

  @override
  Widget build(BuildContext context) {
    final release = updates.release;
    final statusText = _statusText();
    final checking = updates.status == UpdateStatus.checking;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          leading: const Icon(Icons.system_update_alt_rounded),
          title: Text('Argos ${updates.installedVersion ?? ''}'.trim()),
          subtitle: statusText == null ? null : Text(statusText),
          trailing: checking
              ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : null,
        ),
        if (updates.status == UpdateStatus.downloading)
          Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: LinearProgressIndicator(value: updates.progress)),
        if (release != null && release.notes.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
            child: Text(release.notes, style: Theme.of(context).textTheme.bodySmall),
          ),
        if (!checking)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
            child: Align(alignment: AlignmentDirectional.centerEnd, child: _action()),
          ),
      ],
    );
  }

  String? _statusText() {
    final release = updates.release;
    return switch (updates.status) {
      UpdateStatus.checking => 'Buscando actualizaciones…',
      UpdateStatus.upToDate => 'Tienes la última versión',
      UpdateStatus.available => 'Hay una versión nueva: ${release?.version}',
      UpdateStatus.downloading => 'Descargando ${release?.version}…',
      UpdateStatus.needsPermission => 'Permite a Argos instalar apps y vuelve a pulsar Actualizar',
      UpdateStatus.installing => 'Esperando a que el sistema instale ${release?.version}',
      UpdateStatus.error => updates.error ?? 'Error desconocido',
      UpdateStatus.idle => null,
    };
  }

  Widget _action() {
    final release = updates.release;
    if (release != null) {
      return FilledButton(
        onPressed: updates.status == UpdateStatus.downloading ? null : updates.update,
        child: Text('Actualizar a ${release.version}'),
      );
    }
    return TextButton(onPressed: updates.check, child: const Text('Buscar actualizaciones'));
  }
}
