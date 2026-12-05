import 'package:flutter/material.dart';

import '../../domain/models/download_progress.dart';

/// Estado de la descarga en curso: progreso con cancelar, resultado con "abrir carpeta" o error con reintentar.
class DownloadStatusCard extends StatelessWidget {
  final DownloadProgress progress;
  final VoidCallback onCancel;
  final VoidCallback onOpenFolder;
  final VoidCallback onRetry;

  const DownloadStatusCard({
    super.key,
    required this.progress,
    required this.onCancel,
    required this.onOpenFolder,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final failed = progress.status == DownloadStatus.error;
    final done = progress.status == DownloadStatus.completed;
    final running = progress.status == DownloadStatus.downloading || progress.status == DownloadStatus.processing;

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: failed ? scheme.error : (done ? scheme.secondary : scheme.primary.withValues(alpha: 0.6))),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              failed ? (progress.errorMessage ?? 'Error al descargar') : (progress.currentStep ?? progress.status.name),
              style: TextStyle(fontWeight: FontWeight.w600, color: failed ? scheme.error : null),
            ),
            if (running) ...[
              const SizedBox(height: 10),
              LinearProgressIndicator(
                value: progress.status == DownloadStatus.processing ? null : progress.percentage / 100,
                borderRadius: BorderRadius.circular(4),
              ),
              const SizedBox(height: 6),
              Text([progress.speed, progress.eta].whereType<String>().join(' · '), style: Theme.of(context).textTheme.bodySmall),
              Align(alignment: Alignment.centerRight, child: TextButton(onPressed: onCancel, child: const Text('Cancelar'))),
            ],
            if (done) ...[
              if (progress.outputFilePath != null)
                Padding(padding: const EdgeInsets.only(top: 4), child: Text(progress.outputFilePath!, style: Theme.of(context).textTheme.bodySmall)),
              Align(alignment: Alignment.centerRight, child: TextButton(onPressed: onOpenFolder, child: const Text('Abrir carpeta'))),
            ],
            if (failed) Align(alignment: Alignment.centerRight, child: TextButton(onPressed: onRetry, child: const Text('Reintentar'))),
          ],
        ),
      ),
    );
  }
}
