abstract class IScreenMode {
  /// Pantalla completa (horizontal y sin barras del sistema) o la normal (vertical con barras).
  Future<void> setFullscreen(bool fullscreen);
}
