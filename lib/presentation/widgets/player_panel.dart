import 'dart:math';
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/models/video_summary.dart';
import '../app_services.dart';
import 'video_surface.dart';
import 'watch_page.dart';

/// Si al soltar el panel debe quedar en grande (true) o en la tarjeta (false). Una arrastrada
/// rápida manda sobre la posición; si no, gana el lado más cercano.
bool settlesExpanded({required double expansion, required double velocity}) {
  const flingSpeed = 700.0;
  if (velocity <= -flingSpeed) return true;
  if (velocity >= flingSpeed) return false;
  return expansion > 0.5;
}

/// El video en curso: en pantalla completa con sus detalles debajo, o en una tarjeta flotante en
/// la esquina de abajo. Es una sola vista de video que cambia de tamaño con [expansion] (0 =
/// tarjeta, 1 = pantalla completa), así que se puede arrastrar entre los dos estados como en YouTube.
///
/// Va en el cuerpo de la pantalla principal: la barra inferior queda debajo y se recoge al ampliar.
class PlayerPanel extends StatefulWidget {
  static const double _margin = 12;
  static const double _cardMaxWidth = 260;
  static const double _cardWidthFraction = 0.55;
  static const double _videoAspect = 16 / 9;
  static const Duration _settleDuration = Duration(milliseconds: 250);

  final AppServices services;
  final AnimationController expansion;

  /// Espacio que ocupan la barra de estado y los botones del sistema.
  final EdgeInsets systemInsets;

  /// Se llama al tocar el canal en la pantalla completa; el panel ya se ha recogido.
  final ValueChanged<String> onOpenChannel;

  const PlayerPanel({
    super.key,
    required this.services,
    required this.expansion,
    required this.systemInsets,
    required this.onOpenChannel,
  });

  @override
  State<PlayerPanel> createState() => _PlayerPanelState();
}

class _PlayerPanelState extends State<PlayerPanel> with SingleTickerProviderStateMixin {
  /// Mantiene la superficie del video al pasar a la ventana flotante y volver.
  final GlobalKey _surfaceKey = GlobalKey();

  bool _onRight = true;

  /// Desplazamiento horizontal de la tarjeta respecto a su esquina, en píxeles: sigue al dedo al
  /// arrastrar y vuelve a 0 con una animación al soltar.
  late final AnimationController _slide = AnimationController.unbounded(vsync: this);

  AppServices get _services => widget.services;
  AnimationController get _expansion => widget.expansion;

  @override
  void dispose() {
    _slide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_services.nowPlaying, _services.player, _services.pip]),
      builder: (context, _) {
        final video = _services.nowPlaying.video;
        if (video == null) return const SizedBox.shrink();
        if (_services.pip.inPip) return _pipView(video);
        return LayoutBuilder(
          builder: (context, constraints) => AnimatedBuilder(
            animation: Listenable.merge([_expansion, _slide]),
            builder: (context, _) => _panel(context, video, constraints.biggest),
          ),
        );
      },
    );
  }

  /// En la ventana flotante solo se dibuja el video.
  Widget _pipView(VideoSummary video) {
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: AspectRatio(
          aspectRatio: _services.player.state.aspectRatio,
          child: VideoSurface(key: _surfaceKey, player: _services.player, thumbnailUrl: video.thumbnailUrl),
        ),
      ),
    );
  }

  Widget _panel(BuildContext context, VideoSummary video, Size size) {
    final e = _expansion.value;
    final insets = widget.systemInsets;

    // Rectángulo del video en pantalla completa y en la tarjeta; el actual está entre los dos.
    final fullWidth = size.width;
    final fullHeight = fullWidth / PlayerPanel._videoAspect;
    final fullTop = insets.top;
    final cardWidth = min(size.width * PlayerPanel._cardWidthFraction, PlayerPanel._cardMaxWidth);
    final cardHeight = cardWidth / PlayerPanel._videoAspect;
    final minX = PlayerPanel._margin;
    final maxX = size.width - cardWidth - PlayerPanel._margin;
    final cardLeft = ((_onRight ? maxX : minX) + _slide.value).clamp(minX, maxX);
    final cardTop = size.height - cardHeight - PlayerPanel._margin;

    final scale = lerpDouble(cardWidth / fullWidth, 1, e)!;
    final left = lerpDouble(cardLeft, 0, e)!;
    final top = lerpDouble(cardTop, fullTop, e)!;
    final width = fullWidth * scale;
    final height = fullHeight * scale;
    final travel = cardTop - fullTop;

    return Stack(
      children: [
        if (e > 0) Positioned.fill(child: Opacity(opacity: e, child: const ColoredBox(color: AppTheme.background))),
        if (e > 0)
          Positioned(
            left: 0,
            right: 0,
            top: fullTop + fullHeight,
            bottom: 0,
            child: Opacity(
              opacity: e,
              child: Transform.translate(
                offset: Offset(0, top - fullTop),
                child: WatchPage(
                  services: _services,
                  video: video,
                  bottomPadding: insets.bottom,
                  onChannelTap: () => _openChannel(video),
                ),
              ),
            ),
          ),
        Positioned(
          left: left,
          top: top,
          width: width,
          height: height,
          child: _gestures(
            e: e,
            travel: travel,
            cardWidth: cardWidth,
            size: size,
            child: Material(
              color: Colors.black,
              elevation: 8 * (1 - e),
              borderRadius: BorderRadius.circular(12 * (1 - e)),
              clipBehavior: Clip.antiAlias,
              // El video se dibuja siempre al tamaño de pantalla completa y se escala: así la vista
              // nativa no cambia de tamaño en cada fotograma de la animación.
              child: FittedBox(
                fit: BoxFit.fill,
                child: SizedBox(
                  width: fullWidth,
                  height: fullHeight,
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: _services.player.state.aspectRatio,
                      child: VideoSurface(key: _surfaceKey, player: _services.player, thumbnailUrl: video.thumbnailUrl),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (e < 1) _cardControls(e, Rect.fromLTWH(left, top, width, height)),
        if (e > 0) _fullControls(e, Rect.fromLTWH(left, top, width, height)),
      ],
    );
  }

  /// Arrastrar el video en vertical lo amplía o lo recoge siguiendo el dedo; tocar la tarjeta lo
  /// amplía; en la tarjeta, arrastrar hacia los lados la cambia de esquina.
  Widget _gestures({
    required double e,
    required double travel,
    required double cardWidth,
    required Size size,
    required Widget child,
  }) {
    return GestureDetector(
      onTap: () {
        if (e < 0.5) _settle(true);
      },
      onVerticalDragUpdate: (details) => _expansion.value = (_expansion.value - details.delta.dy / travel).clamp(0.0, 1.0),
      onVerticalDragEnd: (details) =>
          _settle(settlesExpanded(expansion: _expansion.value, velocity: details.primaryVelocity ?? 0)),
      onHorizontalDragUpdate: (details) {
        if (e == 0) _slide.value += details.delta.dx;
      },
      onHorizontalDragEnd: (_) => _snapToSide(size.width, cardWidth),
      child: child,
    );
  }

  /// Al soltar la tarjeta, la lleva a la esquina más cercana con una animación corta.
  void _snapToSide(double width, double cardWidth) {
    final restRight = width - cardWidth - PlayerPanel._margin;
    final rest = _onRight ? restRight : PlayerPanel._margin;
    final left = (rest + _slide.value).clamp(PlayerPanel._margin, restRight);
    _onRight = left + cardWidth / 2 > width / 2;
    _slide.value = left - (_onRight ? restRight : PlayerPanel._margin);
    _slide.animateTo(0, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
  }

  /// Pausa y cerrar sobre la tarjeta, y una línea de progreso abajo.
  Widget _cardControls(double e, Rect rect) {
    final player = _services.player;
    final state = player.state;
    final total = state.duration.inMilliseconds;
    return Positioned.fromRect(
      rect: rect,
      child: IgnorePointer(
        ignoring: e > 0.2,
        child: Opacity(
          opacity: 1 - e,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Align(
                alignment: Alignment.topCenter,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      tooltip: state.isPlaying ? 'Pausar' : 'Reproducir',
                      icon: Icon(state.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded),
                      onPressed: player.hasVideo ? player.togglePlayPause : null,
                    ),
                    IconButton(tooltip: 'Cerrar', icon: const Icon(Icons.close_rounded), onPressed: _services.nowPlaying.close),
                  ],
                ),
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

  /// Recoger el video y ventana flotante, arriba del video en pantalla completa.
  Widget _fullControls(double e, Rect rect) {
    return Positioned.fromRect(
      rect: rect,
      child: IgnorePointer(
        ignoring: e < 0.8,
        child: Opacity(
          opacity: e,
          child: Align(
            alignment: Alignment.topCenter,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(tooltip: 'Minimizar', icon: const Icon(Icons.keyboard_arrow_down_rounded), onPressed: () => _settle(false)),
                IconButton(tooltip: 'Ventana flotante', icon: const Icon(Icons.picture_in_picture_alt_rounded), onPressed: _enterPip),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Lleva el panel hasta el final del recorrido. El estado se anota ya, para que la ventana
  /// flotante automática sepa enseguida si el video está en grande.
  void _settle(bool expanded) {
    _services.nowPlaying.setExpanded(expanded);
    _expansion.animateTo(expanded ? 1 : 0, duration: PlayerPanel._settleDuration, curve: Curves.easeOut);
  }

  /// Abrir el canal recoge el video a la tarjeta para ver el canal debajo.
  void _openChannel(VideoSummary video) {
    final channelId = video.channelId;
    if (channelId == null) return;
    _settle(false);
    widget.onOpenChannel(channelId);
  }

  Future<void> _enterPip() async {
    final entered = await _services.pip.enter();
    if (!entered && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Este teléfono no permite la ventana flotante')));
    }
  }
}
