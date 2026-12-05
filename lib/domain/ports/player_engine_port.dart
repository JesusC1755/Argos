import '../models/player_state.dart';

abstract class IPlayerEngine {
  /// Estado del reproductor: se emite al cambiar y cada medio segundo mientras reproduce.
  Stream<PlayerState> get states;

  /// Reproduce el video de [url] con la calidad [height] (null = la mayor) desde [start].
  Future<void> load(String url, {int? height, Duration start = Duration.zero});

  Future<void> play();

  Future<void> pause();

  Future<void> seekTo(Duration position);

  /// Detiene la reproducción y descarta el video cargado.
  Future<void> stop();
}
