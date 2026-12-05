/// Ventana flotante (imagen en imagen) del sistema.
abstract class IPictureInPicture {
  /// `true` al entrar en ventana flotante y `false` al salir (expandirla o cerrarla).
  Stream<bool> get changes;

  /// Si es `true`, al salir de la app con un video sonando se entra sola en ventana flotante.
  Future<void> setAutoEnter(bool enabled);

  /// Pasa a ventana flotante ahora; `false` si el sistema no puede.
  Future<bool> enter();
}
