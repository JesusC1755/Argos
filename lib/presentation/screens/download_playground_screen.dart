import 'package:flutter/material.dart';

import '../../core/utils/formatters.dart';
import '../../domain/models/download_progress.dart';
import '../../domain/models/stream_option.dart';
import '../controllers/download_controller.dart';

/// Pantalla PROVISIONAL para probar la descarga en el teléfono. Se sustituye por la interfaz
/// de YouTube de Argos, donde el botón de descarga usa el mismo [DownloadController].
class DownloadPlaygroundScreen extends StatefulWidget {
  final DownloadController downloads;

  const DownloadPlaygroundScreen({super.key, required this.downloads});

  @override
  State<DownloadPlaygroundScreen> createState() => _DownloadPlaygroundScreenState();
}

class _DownloadPlaygroundScreenState extends State<DownloadPlaygroundScreen> {
  final _url = TextEditingController();

  DownloadController get _d => widget.downloads;

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Argos · descarga')),
      body: ListenableBuilder(
        listenable: _d,
        builder: (context, _) {
          final info = _d.info;
          final progress = _d.progress;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextField(
                controller: _url,
                decoration: const InputDecoration(labelText: 'Enlace de YouTube', border: OutlineInputBorder()),
                onSubmitted: _d.analyze,
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _d.isAnalyzing ? null : () => _d.analyze(_url.text),
                child: Text(_d.isAnalyzing ? 'Analizando…' : 'Analizar'),
              ),
              if (_d.error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_d.error!)),
              if (info != null) ...[
                const SizedBox(height: 16),
                Text(info.title, style: Theme.of(context).textTheme.titleMedium),
                Text('${info.uploader ?? ''} · ${Formatters.formatDuration(info.durationSeconds)}'),
                const SizedBox(height: 8),
                for (final option in [...info.videoOptions, ...info.audioOptions]) _optionTile(option),
              ],
              if (progress != null) _progressCard(progress),
            ],
          );
        },
      ),
    );
  }

  Widget _optionTile(StreamOption option) {
    final size = Formatters.formatSize(option.filesize, approx: option.filesizeIsApprox);
    return ListTile(
      leading: Icon(option.isAudioOnly ? Icons.music_note : Icons.videocam),
      title: Text(option.label),
      subtitle: Text([option.note, size].whereType<String>().join(' · ')),
      trailing: const Icon(Icons.download),
      enabled: !_d.isDownloading,
      onTap: () => _d.start(option),
    );
  }

  Widget _progressCard(DownloadProgress progress) {
    final done = progress.status == DownloadStatus.completed;
    final failed = progress.status == DownloadStatus.error;
    return Card(
      margin: const EdgeInsets.only(top: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(failed ? (progress.errorMessage ?? 'Error') : (progress.currentStep ?? progress.status.name)),
            if (_d.isDownloading) ...[
              const SizedBox(height: 8),
              LinearProgressIndicator(value: progress.percentage / 100),
              const SizedBox(height: 4),
              Text([progress.speed, progress.eta].whereType<String>().join(' · ')),
              TextButton(onPressed: _d.cancel, child: const Text('Cancelar')),
            ],
            if (done) Text(progress.outputFilePath ?? ''),
            if (done) TextButton(onPressed: _d.openFolder, child: const Text('Abrir carpeta')),
            if (failed) TextButton(onPressed: _d.retry, child: const Text('Reintentar')),
          ],
        ),
      ),
    );
  }
}
