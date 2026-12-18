import 'package:flutter/material.dart';

import '../../core/utils/formatters.dart';
import '../controllers/player_controller.dart';
import '../controllers/player_controls_controller.dart';
import '../controllers/subtitles_controller.dart';

/// Controles sobre el video en grande: minimizar (fuera de pantalla completa), subtítulos, calidad y ventana
/// flotante arriba; anterior, play/pausa y siguiente en el centro; y abajo el tiempo, la pantalla completa
/// y la barra de posición. Se ven u ocultan según [controls]; ocultos dejan pasar los toques al video.
class PlayerControlsOverlay extends StatelessWidget {
  final PlayerController player;
  final PlayerControlsController controls;
  final SubtitlesController subtitles;
  final bool isFullscreen;

  /// Espacio que dejan libre los recortes de la pantalla a los lados.
  final EdgeInsets padding;

  final VoidCallback onMinimize;
  final VoidCallback onCaptions;
  final VoidCallback? onQuality;
  final VoidCallback onPip;
  final VoidCallback onToggleFullscreen;

  /// Pasan al video anterior o al siguiente; null los desactiva (no hay a dónde ir).
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  const PlayerControlsOverlay({
    super.key,
    required this.player,
    required this.controls,
    required this.subtitles,
    required this.isFullscreen,
    required this.padding,
    required this.onMinimize,
    required this.onCaptions,
    this.onQuality,
    required this.onPip,
    required this.onToggleFullscreen,
    required this.onPrevious,
    required this.onNext,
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
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _captionsButton(),
                  IconButton(
                    tooltip: 'Calidad de reproducción',
                    icon: const Icon(Icons.hd_outlined),
                    onPressed: onQuality == null ? null : _touch(onQuality!),
                  ),
                  IconButton(
                    tooltip: 'Ventana flotante',
                    icon: const Icon(Icons.picture_in_picture_alt_rounded),
                    onPressed: _touch(onPip),
                  ),
                ],
              ),
            ],
          ),
        ),
        Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _skipButton(Icons.skip_previous_rounded, 'Anterior', onPrevious),
              const SizedBox(width: 16),
              SizedBox.square(dimension: 56, child: Center(child: _centerButton(state.isBuffering, state.isPlaying))),
              const SizedBox(width: 16),
              _skipButton(Icons.skip_next_rounded, 'Siguiente', onNext),
            ],
          ),
        ),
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

  /// Subtítulos: con la rueda mientras se piden las pistas, tachado si el video no tiene y relleno
  /// cuando hay alguno puesto.
  Widget _captionsButton() {
    if (subtitles.isLoading) {
      return const SizedBox.square(
          dimension: 48,
          child: Center(child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))));
    }
    return IconButton(
      tooltip: subtitles.hasNone ? 'Este video no tiene subtítulos' : 'Subtítulos',
      icon: Icon(
        subtitles.hasNone
            ? Icons.closed_caption_disabled_rounded
            : subtitles.selected != null
                ? Icons.closed_caption_rounded
                : Icons.closed_caption_off_rounded,
      ),
      onPressed: subtitles.hasNone ? null : _touch(onCaptions),
    );
  }

  Widget _skipButton(IconData icon, String tooltip, VoidCallback? onPressed) => IconButton(
        iconSize: 32,
        tooltip: tooltip,
        icon: Icon(icon),
        onPressed: onPressed == null ? null : _touch(onPressed),
      );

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
