abstract class ILinks {
  /// Abre [url] fuera de la app (el navegador o la app que la maneje). Devuelve false si no hay
  /// nada que la abra o si no es una dirección web.
  Future<bool> open(String url);
}
