/// Selector de archivos del sistema.
abstract class IFilePicker {
  /// Deja elegir un archivo de texto y devuelve su contenido; null si se cancela.
  /// Lanza una excepción si no se puede leer.
  Future<String?> pickText();
}
