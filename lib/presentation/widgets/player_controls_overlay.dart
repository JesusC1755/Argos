import 'package:flutter/material.dart';

import '../../core/utils/formatters.dart';
import '../controllers/player_controller.dart';
import '../controllers/player_controls_controller.dart';

/// Controles sobre el video en grande: minimizar (fuera de pantalla completa) y ventana flotante arriba, play/pausa en el
/// centro, y abajo el tiempo, la pantalla completa y la barra de posición. Se ven u ocultan según
/// [controls]; ocultos dejan pasar los toques al video.
class PlayerControlsOverlay extends StatelessWidget {
  final PlayerController player;
  final PlayerControlsController controls;
  final bool isFullscreen;

  /// Espacio que dejan libre los recortes de la pantalla a los lados.
  final EdgeInsets padding;

  final VoidCallback onMinimize;
  final VoidCallback onPip;
  final VoidCallback onToggleFullscreen;

  const PlayerControlsOverlay({
    super.key,
    required this.player,
    required this.controls,
    required this.isFullscreen,
    required this.padding,
    required this.onMinimize,
    required this.onPip,
    required this.onToggleFullscreen,
  });

  /// Cada pulsación reinicia la cuenta atrás para que los controles no se oculten mientras se usan.
  VoidCallback _touch(VoidCallback action) => () {
        controls.show();
        action();
      };

  @override
  Widget build(BuildContext context) {
    final visible = controls.isVisible;
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: const Duration(milliseconds: 200),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const IgnorePointer(child: ColoredBox(color: Colors.black38)),
            Padding(padding: EdgeInsets.only(left: padding.left, right: padding.right), child: _content(context)),
          ],
        ),
      ),
    );
  }

  Widget _content(BuildContext context) {
    final state = player.state;
    final total = state.duration.inMilliseconds;
    return Stack(
      fit: StackFit.expand,
      children: [
        Align(
          alignment: Alignment.topCenter,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // En pantalla completa se sale con el botón de abajo: aquí no hay nada que minimizar.
              if (isFullscreen)
                const SizedBox.shrink()
              else
                IconButton(
                  tooltip: 'Minimizar',
                  icon: const Icon(Icons.keyboard_arrow_down_rounded),
                  onPressed: _touch(onMinimize),
                ),
              IconButton(
                tooltip: 'Ventana flotante',
                icon: const Icon(Icons.picture_in_picture_alt_rounded),
                onPressed: _touch(onPip),
              ),
            ],
          ),
        ),
        Center(child: _centerButton(state.isBuffering, state.isPlaying)),
        Align(
          alignment: Alignment.bottomCenter,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Row(
                  children: [
                    Text(
                      '${Formatters.formatDuration(state.position.inSeconds)} / ${Formatters.formatDuration(state.duration.inSeconds)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: isFullscreen ? 'Salir de pantalla completa' : 'Pantalla completa',
                      icon: Icon(isFullscreen ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded),
                      onPressed: _touch(onToggleFullscreen),
                    ),
                  ],
                ),
              ),
              _positionBar(state.position, total),
            ],
          ),
        ),
      ],
    );
  }

  Widget _centerButton(bool buffering, bool playing) {
    if (buffering) return const SizedBox.square(dimension: 36, child: CircularProgressIndicator(strokeWidth: 3));
    return IconButton.filled(
      iconSize: 36,
      style: IconButton.styleFrom(backgroundColor: Colors.black54, foregroundColor: Colors.white),
      tooltip: playing ? 'Pausar' : 'Reproducir',
      icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
      onPressed: player.hasVideo ? _touch(player.togglePlayPause) : null,
    );
  }

  Widget _positionBar(Duration position, int total) {
    final max = total > 0 ? total.toDouble() : 1.0;
    return SliderTheme(
      data: const SliderThemeData(
        trackHeight: 3,
        thumbShape: RoundSliderThumbShape(enabledThumbRadius: 6),
        overlayShape: RoundSliderOverlayShape(overlayRadius: 12),
      ),
      child: Slider(
        value: position.inMilliseconds.toDouble().clamp(0, max),
        max: max,
        onChangeStart: (_) => controls.show(),
        onChanged: total > 0 ? (v) => player.seekTo(Duration(milliseconds: v.round())) : null,
      ),
    );
  }
}
