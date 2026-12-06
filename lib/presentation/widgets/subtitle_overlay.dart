import 'package:flutter/material.dart';

/// El subtítulo que toca, dibujado sobre el video con letras blancas sobre fondo oscuro. Sube
/// cuando se ven los controles para no taparse con la barra de abajo, y no recibe toques.
class SubtitleOverlay extends StatelessWidget {
  /// Lo que se espera libre abajo con los controles a la vista (el tiempo y la barra de posición).
  static const double controlsClearance = 72;
  static const double _margin = 16;

  /// Null cuando no hay nada que enseñar en este momento.
  final String? text;
  final bool isFullscreen;
  final bool controlsVisible;

  /// Espacio que dejan libre los recortes de la pantalla a los lados.
  final EdgeInsets padding;

  const SubtitleOverlay({
    super.key,
    required this.text,
    required this.isFullscreen,
    required this.controlsVisible,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    final text = this.text;
    return IgnorePointer(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: AnimatedPadding(
          duration: const Duration(milliseconds: 200),
          padding: EdgeInsets.fromLTRB(
              _margin + padding.left, 0, _margin + padding.right, controlsVisible ? controlsClearance : _margin),
          child: text == null
              ? const SizedBox.shrink()
              : Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration:
                      BoxDecoration(color: Colors.black.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(4)),
                  child: Text(
                    text,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: isFullscreen ? 20 : 15,
                        fontWeight: FontWeight.w600,
                        height: 1.25),
                  ),
                ),
        ),
      ),
    );
  }
}
