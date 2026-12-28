import 'package:flutter/material.dart';

import '../controllers/update_controller.dart';

/// Aviso de versión nueva sobre la barra inferior, con los botones Actualizar y Después.
class UpdateBanner extends StatelessWidget {
  final UpdateController updates;

  const UpdateBanner({super.key, required this.updates});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: updates,
      builder: (context, _) {
        final release = updates.release;
        if (!updates.showBanner || release == null) return const SizedBox.shrink();
        final scheme = Theme.of(context).colorScheme;
        final downloading = updates.status == UpdateStatus.downloading;
        return Material(
          color: scheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text('Hay una versión nueva (${release.version})', style: Theme.of(context).textTheme.titleSmall)),
                    if (!downloading) TextButton(onPressed: updates.dismiss, child: const Text('Después')),
                    FilledButton(
                      onPressed: downloading ? null : updates.update,
                      child: Text(downloading ? 'Preparando…' : (updates.canReopenInstaller ? 'Instalar' : 'Actualizar')),
                    ),
                  ],
                ),
                if (downloading) Padding(padding: const EdgeInsets.only(right: 8), child: LinearProgressIndicator(value: updates.progress)),
                if (updates.status == UpdateStatus.needsPermission)
                  const Text('Permite a Argos instalar apps y vuelve a pulsar Instalar.'),
                if (updates.status == UpdateStatus.error && updates.error != null)
                  Text(updates.error!, style: TextStyle(color: scheme.error)),
              ],
            ),
          ),
        );
      },
    );
  }
}
