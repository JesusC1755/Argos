/// Interpreta los textos de fecha de YouTube en español ("hace 3 días") para poder ordenarlos.
class RelativeTime {
  static final RegExp _pattern = RegExp(r'hace\s+(\d+)\s+(segundo|minuto|hora|d[ií]a|semana|mes|a[nñ]o)', caseSensitive: false);

  static const Map<String, Duration> _units = {
    'segundo': Duration(seconds: 1),
    'minuto': Duration(minutes: 1),
    'hora': Duration(hours: 1),
    'dia': Duration(days: 1),
    'semana': Duration(days: 7),
    'mes': Duration(days: 30),
    'ano': Duration(days: 365),
  };

  /// Antigüedad aproximada de un texto como `hace 3 días` o `Estrenado hace 2 semanas`; null si no
  /// tiene ese formato.
  static Duration? age(String? text) {
    final match = text == null ? null : _pattern.firstMatch(text);
    if (match == null) return null;
    final unit = match[2]!.toLowerCase().replaceAll('í', 'i').replaceAll('ñ', 'n');
    return _units[unit]! * int.parse(match[1]!);
  }
}
