import 'dart:convert';

/// Interpreta la respuesta del autocompletado: `["texto", ["sugerencia", …], …]`.
class SuggestionsParser {
  static List<String> parse(String json) {
    final decoded = jsonDecode(json);
    if (decoded is! List || decoded.length < 2 || decoded[1] is! List) return const [];
    return [
      for (final item in decoded[1] as List)
        if (item is String && item.trim().isNotEmpty) item.trim(),
    ];
  }
}
