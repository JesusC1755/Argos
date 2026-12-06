/// Ayudantes para leer el JSON del API interno de YouTube. Los renderers se buscan por nombre en
/// todo el árbol, y no por su ruta, para tolerar los cambios de estructura de YouTube.
class YouTubeJson {
  /// Todos los valores bajo la clave [key], a cualquier profundidad.
  static List<Map> collect(Object? node, String key) {
    final out = <Map>[];
    _collect(node, key, out);
    return out;
  }

  /// Valor al final de [path] (claves de mapas e índices de listas); null si algo falta por el camino.
  static Object? at(Object? node, List<Object> path) {
    var current = node;
    for (final step in path) {
      if (step is int) {
        if (current is! List || step >= current.length) return null;
        current = current[step];
      } else {
        if (current is! Map) return null;
        current = current[step];
      }
    }
    return current;
  }

  /// Texto de un campo de YouTube: `simpleText` o las `runs` unidas.
  static String? text(Object? field) {
    if (field is! Map) return null;
    final simple = field['simpleText'];
    if (simple is String) return simple;
    final runs = field['runs'];
    if (runs is List) return runs.map((r) => r is Map ? r['text'] ?? '' : '').join();
    return null;
  }

  /// [text] con los espacios de no separación que usa YouTube («74 K», «4,5 M») cambiados por
  /// espacios normales y sin espacios en los extremos.
  static String plain(String text) => text.replaceAll(RegExp('[\u00a0\u202f]'), ' ').trim();

  /// Como [text], pero ya con [plain] aplicado.
  static String? plainText(Object? field) => switch (text(field)) {
        final String value => plain(value),
        _ => null,
      };

  /// Duración de un texto `3:18` o `1:02:03`; null si no tiene ese formato.
  static Duration? parseDuration(String? text) {
    if (text == null) return null;
    final parts = text.trim().split(':').map(int.tryParse).toList();
    if (parts.isEmpty || parts.length > 3 || parts.contains(null)) return null;
    final numbers = parts.cast<int>().reversed.toList();
    return Duration(seconds: numbers[0], minutes: numbers.length > 1 ? numbers[1] : 0, hours: numbers.length > 2 ? numbers[2] : 0);
  }

  /// Token de "cargar más": el del primer bloque `continuationItemRenderer`. La página trae otros
  /// `continuationCommand` (filtros, menús) que no sirven para paginar.
  static String? nextToken(Object? json) {
    for (final block in collect(json, 'continuationItemRenderer')) {
      final token = at(block, ['continuationEndpoint', 'continuationCommand', 'token']);
      if (token is String && token.isNotEmpty) return token;
    }
    return null;
  }

  static void _collect(Object? node, String key, List<Map> out) {
    if (node is Map) {
      node.forEach((k, v) => k == key && v is Map ? out.add(v) : _collect(v, key, out));
    } else if (node is List) {
      for (final v in node) {
        _collect(v, key, out);
      }
    }
  }
}
