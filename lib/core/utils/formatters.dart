class Formatters {
  static final RegExp _viewCount = RegExp(
    r'^([0-9]+(?:[.,][0-9]+)*)(?:\s*(mil\s+millones|millones|millón|mil|[km]))?\s+(?:de\s+)?(?:visualizaci(?:ón|ones)|vistas?)$',
    caseSensitive: false,
  );

  /// Acorta los recuentos en español para Inicio. Conserva los textos que no reconoce.
  static String? compactViewCount(String? text) {
    if (text == null) return null;
    final match = _viewCount.firstMatch(text.trim());
    if (match == null) return text;

    final count = match[1]!;
    final unit = switch (match[2]?.toLowerCase()) {
      'k' || 'mil' => ' mil',
      'm' || 'millón' || 'millones' => ' M',
      null => '',
      _ => ' mil M',
    };
    final label = count == '1' && unit.isEmpty ? 'vista' : 'vistas';
    return '$count$unit $label';
  }

  static String formatDuration(int? totalSeconds) {
    if (totalSeconds == null || totalSeconds <= 0) return '00:00';
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;

    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  static String formatBytes(int? bytes) {
    if (bytes == null || bytes <= 0) return 'Desconocido';
    final (value, unit) = _scale(bytes);
    return '${value.toStringAsFixed(1)} $unit';
  }

  /// Peso corto para mostrar junto a una opción: `64 MB`, `5.2 MB`, con `~` si es estimado;
  /// null si no se conoce.
  static String? formatSize(int? bytes, {bool approx = false}) {
    if (bytes == null || bytes <= 0) return null;
    final (value, unit) = _scale(bytes);
    return '${approx ? '~' : ''}${value.toStringAsFixed(value >= 10 ? 0 : 1)} $unit';
  }

  static (double, String) _scale(int bytes) {
    const suffixes = ['B', 'KB', 'MB', 'GB', 'TB'];
    var i = 0;
    double d = bytes.toDouble();
    while (d >= 1024 && i < suffixes.length - 1) {
      d /= 1024;
      i++;
    }
    return (d, suffixes[i]);
  }
}
