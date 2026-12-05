import '../models/player_state.dart';

abstract class IPlayerEngine {
  /// Estado del reproductor: se emite al cambiar y cada medio segundo mientras reproduce.
  Stream<PlayerState> get states;

  /// Reproduce el video de [url] con la calidad [height] (null = la mayor) desde [start].
  /// [title], [artist] y [thumbnailUrl] son lo que muestra la notificación de reproducción.
  Future<void> load(
    String url, {
    int? height,
    Duration start = Duration.zero,
    String? title,
    String? artist,
    String? thumbnailUrl,
  });

  Future<void> play();

  Future<void> pause();

  Future<void> seekTo(Duration position);

  /// Detiene la reproducción y descarta el video cargado.
  Future<void> stop();

  /// Evita (o permite de nuevo) que la pantalla se apague sola.
  Future<void> setKeepScreenOn(bool keep);
}
