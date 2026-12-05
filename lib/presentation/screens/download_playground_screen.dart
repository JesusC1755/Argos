import 'package:flutter/material.dart';

import '../../core/utils/formatters.dart';
import '../../domain/models/download_progress.dart';
import '../../domain/models/stream_option.dart';
import '../../infrastructure/native_player_engine.dart';
import '../controllers/download_controller.dart';
import '../controllers/player_controller.dart';

/// Pantalla PROVISIONAL para probar la reproducción y la descarga en el teléfono. Se sustituye
/// por la interfaz de YouTube de Argos, donde el botón de descarga usa el mismo [DownloadController].
class DownloadPlaygroundScreen extends StatefulWidget {
  final DownloadController downloads;
  final PlayerController player;

  const DownloadPlaygroundScreen({super.key, required this.downloads, required this.player});

  @override
  State<DownloadPlaygroundScreen> createState() => _DownloadPlaygroundScreenState();
}

class _DownloadPlaygroundScreenState extends State<DownloadPlaygroundScreen> {
  final _url = TextEditingController();

  DownloadController get _d => widget.downloads;
  PlayerController get _p => widget.player;

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Argos · pruebas')),
      body: ListenableBuilder(
        listenable: Listenable.merge([_d, _p]),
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
              if (_p.hasVideo) _playerArea(),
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
      trailing: option.isAudioOnly
          ? const Icon(Icons.download)
          : Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(
                tooltip: 'Reproducir',
                icon: const Icon(Icons.play_circle),
                onPressed: () => _p.play(_d.info!, option),
              ),
              const Icon(Icons.download),
            ]),
      enabled: !_d.isDownloading,
      onTap: () => _d.start(option),
    );
  }

  Widget _playerArea() {
    final state = _p.state;
    final max = state.duration.inMilliseconds.toDouble();
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        children: [
          AspectRatio(
            aspectRatio: state.aspectRatio,
            child: Stack(
              alignment: Alignment.center,
              children: [
                const AndroidView(viewType: NativePlayerEngine.viewType),
                if (state.isBuffering) const CircularProgressIndicator(),
              ],
            ),
          ),
          if (state.error != null) Text(state.error!),
          Slider(
            value: state.position.inMilliseconds.toDouble().clamp(0, max > 0 ? max : 1),
            max: max > 0 ? max : 1,
            onChanged: max > 0 ? (v) => _p.seekTo(Duration(milliseconds: v.round())) : null,
          ),
          Row(
            children: [
              IconButton(
                icon: Icon(state.isPlaying ? Icons.pause : Icons.play_arrow),
                onPressed: _p.togglePlayPause,
              ),
              Text('${Formatters.formatDuration(state.position.inSeconds)} / ${Formatters.formatDuration(state.duration.inSeconds)}'),
              const Spacer(),
              Text(_p.quality?.label ?? ''),
            ],
          ),
        ],
      ),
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
