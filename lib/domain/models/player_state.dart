/// Estado del reproductor que publica el lado nativo.
class PlayerState {
  final bool isPlaying;
  final bool isBuffering;

  /// El video llegó al final. Vuelve a ser falso al buscar otro punto o cargar otro video.
  final bool isEnded;
  final Duration position;
  final Duration duration;
  final Duration buffered;
  final int videoWidth;
  final int videoHeight;
  final String? error;
  final bool verificationRequired;

  const PlayerState({
    this.isPlaying = false,
    this.isBuffering = false,
    this.isEnded = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.buffered = Duration.zero,
    this.videoWidth = 0,
    this.videoHeight = 0,
    this.error,
    this.verificationRequired = false,
  });

  /// Proporción del video; 16:9 mientras no se conoce.
  double get aspectRatio => videoWidth > 0 && videoHeight > 0 ? videoWidth / videoHeight : 16 / 9;
}
