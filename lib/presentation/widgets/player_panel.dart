import 'dart:async';
import 'dart:math';
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/models/subtitle.dart';
import '../../domain/models/video_summary.dart';
import '../app_services.dart';
import '../controllers/player_controls_controller.dart';
import 'player_controls_overlay.dart';
import 'quality_sheet.dart';
import 'subtitle_overlay.dart';
import 'subtitles_sheet.dart';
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
/// una esquina. Es una sola vista de video que cambia de tamaño con [expansion] (0 =
/// tarjeta, 1 = pantalla completa), así que se puede arrastrar entre los dos estados como en YouTube.
///
/// Va en el cuerpo de la pantalla principal: la barra inferior queda debajo y se recoge al ampliar.
class PlayerPanel extends StatefulWidget {
  static const double _margin = 12;
  static const double _cardMaxWidth = 260;
  static const double _cardWidthFraction = 0.55;
  static const double _videoAspect = 16 / 9;
  static const Duration _settleDuration = Duration(milliseconds: 250);
  static const Duration _seekStep = Duration(seconds: 10);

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

  /// Esquina de la tarjeta. Al ampliar y recoger el video siempre vuelve a la de abajo.
  bool _onRight = true;
  bool _onBottom = true;

  /// Cuánto se ha separado la tarjeta de su esquina, en píxeles. Sigue al dedo al arrastrarla; al
  /// soltarla se multiplica por [_release], que baja de 1 a 0 y la lleva a la esquina más cercana.
  Offset _drag = Offset.zero;
  late final AnimationController _release = AnimationController(vsync: this, duration: const Duration(milliseconds: 200));

  /// Verdadero mientras el dedo arrastra la tarjeta (y no el video grande).
  bool _movingCard = false;

  bool _doubleTapForward = false;
  ({String videoId, bool forward})? _seekFeedback;
  Timer? _seekFeedbackTimer;

  late final PlayerControlsController _controls = PlayerControlsController(player: widget.services.player);

  AppServices get _services => widget.services;
  AnimationController get _expansion => widget.expansion;

  @override
  void initState() {
    super.initState();
    _expansion.addStatusListener(_onExpansionStatus);
  }

  @override
  void dispose() {
    _expansion.removeStatusListener(_onExpansionStatus);
    _seekFeedbackTimer?.cancel();
    _release.dispose();
    _controls.dispose();
    super.dispose();
  }

  /// Con el video en grande la tarjeta no se ve: es el momento de devolverla a la esquina de
  /// abajo sin que se note, para que al recoger el video baje hacia ella.
  void _onExpansionStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && _expansion.value == 1) _onBottom = true;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_services.nowPlaying, _services.player, _services.pip, _services.fullscreen, _services.queue, _services.subtitles, _controls]),
      builder: (context, _) {
        final video = _services.nowPlaying.video;
        if (video == null) return const SizedBox.shrink();
        if (_services.pip.inPip) return _pipView(video);
        return LayoutBuilder(
          builder: (context, constraints) => AnimatedBuilder(
            animation: Listenable.merge([_expansion, _release]),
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
          child: _videoSurface(video),
        ),
      ),
    );
  }

  Widget _videoSurface(VideoSummary video) => VideoSurface(
        key: _surfaceKey,
        player: _services.player,
        thumbnailUrl: video.thumbnailUrl,
        isPreparing: _services.nowPlaying.isPreparing,
      );

  Widget _panel(BuildContext context, VideoSummary video, Size size) {
    final fullscreen = _services.fullscreen.isFullscreen;
    final e = fullscreen ? 1.0 : _expansion.value;
    final insets = widget.systemInsets;

    // Rectángulo del video en grande y en la tarjeta; el actual está entre los dos. En pantalla
    // completa el video ocupa todo y se ajusta a su proporción dentro.
    final fullWidth = size.width;
    final fullHeight = fullscreen ? size.height : fullWidth / PlayerPanel._videoAspect;
    final fullTop = fullscreen ? 0.0 : insets.top;
    final cardWidth = min(size.width * PlayerPanel._cardWidthFraction, PlayerPanel._cardMaxWidth);
    final cardHeight = cardWidth / PlayerPanel._videoAspect;
    final cardSize = Size(cardWidth, cardHeight);
    final cardPosition = _position(size, cardSize, _drag * _release.value);
    final cardLeft = cardPosition.dx;
    final cardTop = cardPosition.dy;

    final scale = lerpDouble(cardWidth / fullWidth, 1, e)!;
    final left = lerpDouble(cardLeft, 0, e)!;
    final top = lerpDouble(cardTop, fullTop, e)!;
    final width = fullWidth * scale;
    final height = fullHeight * scale;
    final travel = cardTop - fullTop;
    final rect = Rect.fromLTWH(left, top, width, height);
    final feedback = _seekFeedback;

    return Stack(
      children: [
        if (e > 0)
          Positioned.fill(child: Opacity(opacity: e, child: ColoredBox(color: fullscreen ? Colors.black : AppTheme.background))),
        if (e > 0 && !fullscreen)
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
                  onOpenChannel: _openChannel,
                ),
              ),
            ),
          ),
        Positioned.fromRect(
          rect: rect,
          child: _gestures(
            videoId: video.id,
            e: e,
            fullscreen: fullscreen,
            travel: travel,
            size: size,
            cardSize: cardSize,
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
                      child: _videoSurface(video),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (e < 1) _cardControls(e, rect),
        if (e > 0) _fullControls(e, rect, fullscreen),
        if (e == 1 && feedback != null && feedback.videoId == video.id)
          Positioned.fromRect(rect: rect, child: _seekIndicator(feedback.forward)),
      ],
    );
  }

  /// Con el video en grande, arrastrarlo hacia abajo lo recoge siguiendo el dedo. Con la tarjeta,
  /// arrastrarla la mueve libremente y al soltar va a la esquina más cercana; tocarla amplía el video.
  Widget _gestures({
    required String videoId,
    required double e,
    required bool fullscreen,
    required double travel,
    required Size size,
    required Size cardSize,
    required Widget child,
  }) {
    final onTap = e < 0.5 ? () => _settle(true) : _controls.toggle;
    final canDoubleTap = e == 1 && _services.player.canSeek;
    final surface = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      onDoubleTapDown: canDoubleTap ? (details) => _doubleTapForward = details.localPosition.dx >= size.width / 2 : null,
      onDoubleTap: canDoubleTap ? () => _seekFromDoubleTap(videoId) : null,
      child: child,
    );
    if (fullscreen) return surface;
    return GestureDetector(
      onPanStart: (_) {
        _movingCard = _expansion.value == 0;
        if (_movingCard) {
          // Se parte de donde está ahora (aunque la animación de la suelta siga a medias), no del
          // desplazamiento que quedó de la vez anterior.
          _release.stop();
          _drag = _drag * _release.value;
          _release.value = 1;
        }
      },
      onPanUpdate: (details) {
        if (_movingCard) {
          setState(() => _drag += details.delta);
        } else {
          _expansion.value = (_expansion.value - details.delta.dy / travel).clamp(0.0, 1.0);
        }
      },
      onPanEnd: (details) {
        if (_movingCard) {
          _snapToCorner(size, cardSize);
        } else {
          _settle(settlesExpanded(expansion: _expansion.value, velocity: details.velocity.pixelsPerSecond.dy));
        }
      },
      child: surface,
    );
  }

  void _seekFromDoubleTap(String videoId) {
    final player = _services.player;
    if (_services.nowPlaying.video?.id != videoId || !player.canSeek) return;

    final forward = _doubleTapForward;
    player.seekBy(forward ? PlayerPanel._seekStep : -PlayerPanel._seekStep);
    _seekFeedbackTimer?.cancel();
    setState(() => _seekFeedback = (videoId: videoId, forward: forward));
    _seekFeedbackTimer = Timer(const Duration(milliseconds: 650), () {
      setState(() => _seekFeedback = null);
    });
  }

  Widget _seekIndicator(bool forward) {
    final seconds = PlayerPanel._seekStep.inSeconds;
    return IgnorePointer(
      child: Align(
        alignment: Alignment(forward ? 0.7 : -0.7, 0),
        child: DecoratedBox(
          decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(24)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text(
              '${forward ? '+' : '−'}$seconds s',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              semanticsLabel: '${forward ? 'Avance' : 'Retroceso'} de $seconds segundos',
            ),
          ),
        ),
      ),
    );
  }

  /// Esquina de la tarjeta. Las de arriba quedan bajo la barra de título de las pantallas.
  Offset _corner(Size size, Size card, {required bool right, required bool bottom}) {
    const margin = PlayerPanel._margin;
    return Offset(
      right ? size.width - card.width - margin : margin,
      bottom ? size.height - card.height - margin : widget.systemInsets.top + kToolbarHeight + margin,
    );
  }

  /// Dónde está la tarjeta: su esquina más lo que se ha separado de ella ([drag]), sin salirse
  /// del espacio entre las cuatro esquinas.
  Offset _position(Size size, Size card, Offset drag) {
    final topLeft = _corner(size, card, right: false, bottom: false);
    final bottomRight = _corner(size, card, right: true, bottom: true);
    final raw = _corner(size, card, right: _onRight, bottom: _onBottom) + drag;
    return Offset(raw.dx.clamp(topLeft.dx, bottomRight.dx), raw.dy.clamp(topLeft.dy, bottomRight.dy));
  }

  /// Al soltar la tarjeta, la lleva a la esquina más cercana con una animación corta.
  void _snapToCorner(Size size, Size card) {
    final position = _position(size, card, _drag);
    _onRight = position.dx + card.width / 2 > size.width / 2;
    _onBottom = position.dy + card.height / 2 > size.height / 2;
    _drag = position - _corner(size, card, right: _onRight, bottom: _onBottom);
    _release.value = 1;
    _release.animateTo(0, curve: Curves.easeOut);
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

  /// Controles del video en grande; se desvanecen al recogerlo a la tarjeta.
  Widget _fullControls(double e, Rect rect, bool fullscreen) {
    return Positioned.fromRect(
      rect: rect,
      child: IgnorePointer(
        ignoring: e < 0.8,
        child: Opacity(
          opacity: e,
          child: Stack(
            fit: StackFit.expand,
            children: [
              PlayerControlsOverlay(
                player: _services.player,
                controls: _controls,
                subtitles: _services.subtitles,
                isFullscreen: fullscreen,
                padding: widget.systemInsets,
                onMinimize: () => _settle(false),
                onCaptions: _openCaptions,
                onQuality: _services.player.hasVideo ? _openQuality : null,
                onPip: _enterPip,
                onToggleFullscreen: _services.fullscreen.toggle,
                onPrevious: _services.queue.canGoPrevious ? _services.queue.previous : null,
                onNext: _services.queue.canGoNext ? _services.queue.next : null,
              ),
              SubtitleOverlay(
                text: _services.subtitles.lineAt(_services.player.state.position),
                isFullscreen: fullscreen,
                controlsVisible: _controls.isVisible,
                padding: widget.systemInsets,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openQuality() async {
    final info = _services.downloads.info;
    if (info == null || info.videoOptions.isEmpty || info.url != _services.nowPlaying.video?.url) return;

    final player = _services.player;
    await showQualitySheet(
      context,
      options: info.videoOptions,
      current: player.quality,
      onSelected: (option) {
        if (mounted && identical(_services.downloads.info, info) && info.url == _services.nowPlaying.video?.url) {
          player.play(info, option);
        }
      },
    );
  }

  /// Pide las pistas del video y abre la lista de idiomas; si no hay, lo avisa.
  Future<void> _openCaptions() async {
    final subtitles = _services.subtitles;
    await subtitles.loadTracks();
    if (!mounted) return;
    final message = subtitles.hasNone
        ? 'Este video no tiene subtítulos'
        : !subtitles.tracksLoaded
            ? subtitles.error ?? 'No se pudieron cargar los subtítulos'
            : null;
    if (message != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      return;
    }
    await showSubtitlesSheet(context, tracks: subtitles.tracks, selected: subtitles.selected, onSelected: _selectSubtitles);
  }

  /// Pone el idioma elegido; si YouTube no lo da (p. ej. una traducción que rechaza), lo dice.
  Future<void> _selectSubtitles(SubtitleTrack? track) async {
    final subtitles = _services.subtitles;
    await subtitles.select(track);
    final error = subtitles.error;
    if (!mounted || error == null) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
  }

  /// Lleva el panel hasta el final del recorrido. El estado se anota ya, para que la ventana
  /// flotante automática sepa enseguida si el video está en grande.
  void _settle(bool expanded) {
    if (expanded) _controls.show();
    _services.nowPlaying.setExpanded(expanded);
    _expansion.animateTo(expanded ? 1 : 0, duration: PlayerPanel._settleDuration, curve: Curves.easeOut);
  }

  /// Abrir el canal recoge el video a la tarjeta para ver el canal debajo.
  void _openChannel(String channelId) {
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
