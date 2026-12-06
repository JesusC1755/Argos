import '../../domain/models/video_summary.dart';

/// Deduce de qué canal habla una búsqueda cuando YouTube no lo destaca: si lo que se escribió
/// nombra al canal de alguno de los primeros resultados («shakira dai dai» → Shakira), es ese.
///
/// Se exige que todas las palabras del nombre del canal estén en la búsqueda, así «Shakira» casa
/// con «shakira dai dai» pero «ShakiraVEVO» no.
class QueryChannelMatcher {
  /// Cuántos de los primeros resultados se miran.
  static const int _topResults = 10;

  /// Un nombre más corto que esto no se toma como nombre de un canal (evita casar con «U» o «Q»).
  static const int _minNameLength = 3;

  /// El primer video de [results] cuyo canal se nombra en [query]; null si ninguno.
  static VideoSummary? find(String query, List<VideoSummary> results) {
    final queryWords = words(query).toSet();
    if (queryWords.isEmpty) return null;
    for (final video in results.take(_topResults)) {
      if (video.channelId == null) continue;
      final name = words(video.channel);
      if (name.join().length >= _minNameLength && name.every(queryWords.contains)) return video;
    }
    return null;
  }

  /// Las palabras de [text] en minúsculas y sin tildes ni signos: `Beyoncé - Topic` → `beyonce topic`.
  static List<String> words(String text) {
    const accents = {'á': 'a', 'à': 'a', 'ä': 'a', 'â': 'a', 'é': 'e', 'è': 'e', 'ë': 'e', 'ê': 'e', 'í': 'i', 'ì': 'i', 'ï': 'i', 'î': 'i', 'ó': 'o', 'ò': 'o', 'ö': 'o', 'ô': 'o', 'ú': 'u', 'ù': 'u', 'ü': 'u', 'û': 'u', 'ñ': 'n', 'ç': 'c'};
    final plain = text.toLowerCase().replaceAllMapped(RegExp('[${accents.keys.join()}]'), (m) => accents[m[0]]!);
    return plain.split(RegExp(r'[^a-z0-9]+')).where((w) => w.isNotEmpty).toList();
  }
}
