import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../domain/models/media_info.dart';
import '../../domain/models/video_summary.dart';
import '../../infrastructure/native_player_engine.dart';
import '../app_services.dart';
import '../controllers/download_controller.dart';
import '../controllers/playback_progress_recorder.dart';
import '../controllers/player_controller.dart';
import '../navigation.dart';
import '../widgets/download_sheet.dart';
import '../widgets/download_status_card.dart';
import '../widgets/quality_sheet.dart';
import '../widgets/video_tile.dart';

/// Reproduce un video sin anuncios, con selector de calidad y el botón de descarga.
class WatchScreen extends StatefulWidget {
  final AppServices services;
  final VideoSummary video;

  const WatchScreen({super.key, required this.services, required this.video});

  @override
  State<WatchScreen> createState() => _WatchScreenState();
}

class _WatchScreenState extends State<WatchScreen> {
  late final PlayerController _player = PlayerController(engine: widget.services.player);
  late final DownloadController _downloads =
      DownloadController(engine: widget.services.media, folders: widget.services.folders);
  late final PlaybackProgressRecorder _recorder;

  @override
  void initState() {
    super.initState();
    _recorder = PlaybackProgressRecorder(player: _player, history: widget.services.watchHistory, video: widget.video);
    _prepare();
  }

  /// Analiza el video y lo reproduce en la mejor calidad, desde donde se dejó si ya se había visto.
  Future<void> _prepare() async {
    final history = widget.services.watchHistory;
    final resumeAt = history.resumeAt(widget.video.id) ?? Duration.zero;
    await _downloads.analyze(widget.video.url);
    final info = _downloads.info;
    if (!mounted || info == null || info.videoOptions.isEmpty) return;
    await _player.play(info, info.videoOptions.first, start: resumeAt);
    history.record(widget.video);
    await _downloads.restoreActiveDownload();
  }

  @override
  void dispose() {
    _recorder.dispose();
    _player.dispose();
    _downloads.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: ListenableBuilder(
        listenable: Listenable.merge([_player, _downloads]),
        builder: (context, _) {
          final info = _downloads.info;
          final progress = _downloads.progress;
          return ListView(
            children: [
              _PlayerArea(player: _player, thumbnailUrl: widget.video.thumbnailUrl),
              _Details(video: widget.video, info: info, onChannelTap: _openChannel),
              if (_downloads.error != null) _ErrorText(_downloads.error!, onRetry: _prepare),
              if (info != null) _actions(info),
              if (progress != null)
                DownloadStatusCard(
                  progress: progress,
                  onCancel: _downloads.cancel,
                  onOpenFolder: _downloads.openFolder,
                  onRetry: _downloads.retry,
                ),
            ],
          );
        },
      ),
    );
  }

  void _openChannel() {
    final channelId = widget.video.channelId;
    if (channelId != null) openChannel(context, widget.services, channelId);
  }

  Widget _actions(MediaInfo info) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          OutlinedButton.icon(
            icon: const Icon(Icons.high_quality_rounded),
            label: Text(_player.quality?.label ?? 'Calidad'),
            onPressed: () => showQualitySheet(
              context,
              options: info.videoOptions,
              current: _player.quality,
              onSelected: (option) => _player.play(info, option),
            ),
          ),
          const SizedBox(width: 12),
          FilledButton.icon(
            icon: const Icon(Icons.download_rounded),
            label: const Text('Descargar'),
            onPressed: _downloads.isDownloading
                ? null
                : () => showDownloadSheet(context, info: info, onSelected: _downloads.start),
          ),
        ],
      ),
    );
  }
}

/// Video con la miniatura debajo mientras carga, la barra de posición y play/pausa.
class _PlayerArea extends StatelessWidget {
  final PlayerController player;
  final String? thumbnailUrl;

  const _PlayerArea({required this.player, required this.thumbnailUrl});

  @override
  Widget build(BuildContext context) {
    final state = player.state;
    final max = state.duration.inMilliseconds.toDouble();
    return Column(
      children: [
        AspectRatio(
          aspectRatio: state.aspectRatio,
          child: Stack(
            fit: StackFit.expand,
            alignment: Alignment.center,
            children: [
              VideoThumbnail(url: thumbnailUrl),
              if (player.hasVideo) const AndroidView(viewType: NativePlayerEngine.viewType),
              if (state.isBuffering || !player.hasVideo) const Center(child: CircularProgressIndicator()),
            ],
          ),
        ),
        if (state.error != null)
          Padding(padding: const EdgeInsets.all(8), child: Text(state.error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
        Slider(
          value: state.position.inMilliseconds.toDouble().clamp(0, max > 0 ? max : 1),
          max: max > 0 ? max : 1,
          onChanged: max > 0 ? (v) => player.seekTo(Duration(milliseconds: v.round())) : null,
        ),
        Row(
          children: [
            IconButton(
              icon: Icon(state.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded),
              onPressed: player.hasVideo ? player.togglePlayPause : null,
            ),
            Text(
              '${Formatters.formatDuration(state.position.inSeconds)} / ${Formatters.formatDuration(state.duration.inSeconds)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ],
    );
  }
}

class _Details extends StatelessWidget {
  final VideoSummary video;
  final MediaInfo? info;
  final VoidCallback onChannelTap;

  const _Details({required this.video, required this.info, required this.onChannelTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final details = [video.viewsText, video.publishedText].whereType<String>().where((s) => s.isNotEmpty);
    final channelStyle = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.secondary, fontWeight: FontWeight.w600);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(info?.title ?? video.title, style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          InkWell(
            onTap: video.channelId == null ? null : onChannelTap,
            child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text(video.channel, style: channelStyle)),
          ),
          if (details.isNotEmpty) Text(details.join(' · '), style: theme.textTheme.bodySmall?.copyWith(color: AppTheme.muted)),
        ],
      ),
    );
  }
}

class _ErrorText extends StatelessWidget {
  final String text;
  final VoidCallback onRetry;

  const _ErrorText(this.text, {required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          Text(text, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          TextButton(onPressed: onRetry, child: const Text('Reintentar')),
        ],
      ),
    );
  }
}
