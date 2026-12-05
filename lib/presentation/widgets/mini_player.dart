import 'package:flutter/material.dart';

import '../app_services.dart';
import '../navigation.dart';
import 'video_surface.dart';
import 'video_tile.dart';

/// Tarjeta flotante con el video que sigue sonando tras salir de su pantalla, como el
/// mini-reproductor de YouTube: va sobre el contenido, en una esquina de abajo, con pausa y
/// cerrar sobre el video. Tocarla vuelve al video; arrastrarla a los lados la cambia de esquina.
///
/// Se coloca en el cuerpo de la pantalla, así que siempre queda encima de la barra inferior,
/// también cuando esta se recoge.
class MiniPlayer extends StatefulWidget {
  static const double _margin = 12;
  static const double _maxWidth = 260;
  static const double _widthFraction = 0.55;

  final AppServices services;

  const MiniPlayer({super.key, required this.services});

  @override
  State<MiniPlayer> createState() => _MiniPlayerState();
}

class _MiniPlayerState extends State<MiniPlayer> {
  bool _onRight = true;

  /// Cuánto se ha arrastrado desde la esquina mientras el dedo está puesto.
  double _drag = 0;
  bool _dragging = false;

  AppServices get _services => widget.services;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_services.nowPlaying, _services.player]),
      builder: (context, _) {
        final video = _services.nowPlaying.video;
        if (video == null) return const SizedBox.shrink();
        return LayoutBuilder(
          builder: (context, constraints) {
            final width = (constraints.maxWidth * MiniPlayer._widthFraction).clamp(0.0, MiniPlayer._maxWidth);
            final minX = MiniPlayer._margin;
            final maxX = constraints.maxWidth - width - MiniPlayer._margin;
            final x = ((_onRight ? maxX : minX) + _drag).clamp(minX, maxX);
            return Stack(
              children: [
                AnimatedPositioned(
                  duration: _dragging ? Duration.zero : const Duration(milliseconds: 200),
                  curve: Curves.easeOut,
                  left: x,
                  bottom: MiniPlayer._margin,
                  width: width,
                  child: GestureDetector(
                    onHorizontalDragStart: (_) => _dragging = true,
                    onHorizontalDragUpdate: (details) => setState(() => _drag += details.delta.dx),
                    onHorizontalDragEnd: (_) => setState(() {
                      _onRight = x + width / 2 > constraints.maxWidth / 2;
                      _drag = 0;
                      _dragging = false;
                    }),
                    child: _Card(services: _services, thumbnailUrl: video.thumbnailUrl, onTap: () => openVideo(context, _services, video)),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _Card extends StatelessWidget {
  final AppServices services;
  final String? thumbnailUrl;
  final VoidCallback onTap;

  const _Card({required this.services, required this.thumbnailUrl, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final player = services.player;
    final state = player.state;
    final total = state.duration.inMilliseconds;
    return Material(
      color: Colors.black,
      elevation: 8,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: Stack(
            fit: StackFit.expand,
            children: [
              _video(),
              const DecoratedBox(decoration: BoxDecoration(color: Colors.black26)),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    tooltip: state.isPlaying ? 'Pausar' : 'Reproducir',
                    icon: Icon(state.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded),
                    onPressed: player.hasVideo ? player.togglePlayPause : null,
                  ),
                  IconButton(tooltip: 'Cerrar', icon: const Icon(Icons.close_rounded), onPressed: services.nowPlaying.close),
                ],
              ),
              if (total > 0)
                Align(
                  alignment: Alignment.bottomCenter,
                  child: LinearProgressIndicator(value: state.position.inMilliseconds / total, minHeight: 2),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// El video entero (con franjas negras si no es 16:9). Si la pantalla del video está abierta, es
  /// ella quien lo recibe y aquí queda la miniatura.
  Widget _video() {
    final showVideo = !services.nowPlaying.isWatchScreenOpen;
    return Center(
      child: AspectRatio(
        aspectRatio: services.player.state.aspectRatio,
        child: showVideo
            ? VideoSurface(player: services.player, thumbnailUrl: thumbnailUrl, keepScreenOn: false, compact: true)
            : VideoThumbnail(url: thumbnailUrl),
      ),
    );
  }
}
