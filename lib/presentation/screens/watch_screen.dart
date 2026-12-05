import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../domain/models/media_info.dart';
import '../../domain/models/video_summary.dart';
import '../../infrastructure/native_player_engine.dart';
import '../app_services.dart';
import '../controllers/download_controller.dart';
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
  /// Mantiene la superficie del video al pasar a la ventana flotante y volver.
  final GlobalKey _surfaceKey = GlobalKey();

  AppServices get _services => widget.services;
  PlayerController get _player => _services.player;
  DownloadController get _downloads => _services.downloads;

  @override
  void initState() {
    super.initState();
    _services.nowPlaying.open(widget.video);
    _services.pip.setVideoOnScreen(true);
  }

  @override
  void dispose() {
    _services.pip.setVideoOnScreen(false);
    super.dispose();
  }

  /// El video deja de estar a la vista al empezar la animación de salida, no al terminarla:
  /// si se sale de la app en medio, la ventana flotante mostraría la pantalla de debajo.
  void _onPop(bool didPop, Object? result) {
    if (didPop) _services.pip.setVideoOnScreen(false);
  }

  /// El video que suena ahora; puede no ser el de este widget si se abrió otro desde el canal.
  VideoSummary get _video => _services.nowPlaying.video ?? widget.video;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      onPopInvokedWithResult: _onPop,
      child: ListenableBuilder(
        listenable: Listenable.merge([_services.nowPlaying, _player, _downloads, _services.pip]),
        builder: (context, _) {
          if (_services.pip.inPip) return _pipView();
          final info = _downloads.info;
          final progress = _downloads.progress;
          return Scaffold(
            appBar: AppBar(
              actions: [
                IconButton(tooltip: 'Ventana flotante', icon: const Icon(Icons.picture_in_picture_alt_rounded), onPressed: _enterPip),
              ],
            ),
            body: ListView(
              children: [
                _PlayerArea(player: _player, surfaceKey: _surfaceKey, thumbnailUrl: _video.thumbnailUrl),
                _Details(video: _video, info: info, onChannelTap: _openChannel),
                if (_downloads.error != null) _ErrorText(_downloads.error!, onRetry: _services.nowPlaying.retry),
                if (info != null) _actions(info),
                if (progress != null)
                  DownloadStatusCard(
                    progress: progress,
                    onCancel: _downloads.cancel,
                    onOpenFolder: _downloads.openFolder,
                    onRetry: _downloads.retry,
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// En la ventana flotante solo se dibuja el video.
  Widget _pipView() {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: AspectRatio(
          aspectRatio: _player.state.aspectRatio,
          child: _VideoSurface(key: _surfaceKey, player: _player, thumbnailUrl: _video.thumbnailUrl),
        ),
      ),
    );
  }

  Future<void> _enterPip() async {
    final entered = await _services.pip.enter();
    if (!entered && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Este teléfono no permite la ventana flotante')));
    }
  }

  /// La ventana flotante muestra lo que haya en pantalla: mientras se ve el canal no debe abrirse sola.
  Future<void> _openChannel() async {
    final channelId = _video.channelId;
    if (channelId == null) return;
    await _services.pip.setVideoOnScreen(false);
    if (!mounted) return;
    await openChannel(context, _services, channelId);
    _services.pip.setVideoOnScreen(true);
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

/// Video con la barra de posición y play/pausa.
class _PlayerArea extends StatelessWidget {
  final PlayerController player;
  final GlobalKey surfaceKey;
  final String? thumbnailUrl;

  const _PlayerArea({required this.player, required this.surfaceKey, required this.thumbnailUrl});

  @override
  Widget build(BuildContext context) {
    final state = player.state;
    final max = state.duration.inMilliseconds.toDouble();
    return Column(
      children: [
        AspectRatio(
          aspectRatio: state.aspectRatio,
          child: _VideoSurface(key: surfaceKey, player: player, thumbnailUrl: thumbnailUrl),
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

/// El video, con la miniatura debajo mientras carga.
class _VideoSurface extends StatelessWidget {
  final PlayerController player;
  final String? thumbnailUrl;

  const _VideoSurface({super.key, required this.player, required this.thumbnailUrl});

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      alignment: Alignment.center,
      children: [
        VideoThumbnail(url: thumbnailUrl),
        if (player.hasVideo) const AndroidView(viewType: NativePlayerEngine.viewType),
        if (player.state.isBuffering || !player.hasVideo) const Center(child: CircularProgressIndicator()),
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
