import '../../domain/models/subtitle.dart';

/// Convierte un archivo WebVTT en los textos con su tiempo.
///
/// Las pistas generadas automáticamente ([rolling]) repiten cada línea en dos textos seguidos
/// (primero como segunda línea y luego como primera) y llevan además textos de una centésima que
/// solo sirven para el desplazamiento; de cada texto solo se queda la línea nueva, la última.
class VttParser {
  /// Un texto que dura menos que esto en una pista [rolling] es de relleno.
  static const Duration _minRollingDuration = Duration(milliseconds: 100);

  static final RegExp _timing =
      RegExp(r'((?:\d+:)?\d{1,2}:\d{2}[.,]\d{1,3})\s*-->\s*((?:\d+:)?\d{1,2}:\d{2}[.,]\d{1,3})');
  static final RegExp _tags = RegExp(r'<[^>]*>');

  static List<SubtitleCue> parse(String vtt, {bool rolling = false}) {
    final cues = <SubtitleCue>[];
    for (final block in vtt.replaceAll('\r\n', '\n').split(RegExp(r'\n{2,}'))) {
      final lines = block.split('\n');
      final timingIndex = lines.indexWhere(_timing.hasMatch);
      if (timingIndex < 0) continue;
      final match = _timing.firstMatch(lines[timingIndex])!;
      final start = _time(match.group(1)!);
      final end = _time(match.group(2)!);
      if (rolling && end - start < _minRollingDuration) continue;

      var text = [
        for (final line in lines.skip(timingIndex + 1))
          if (_clean(line) case final cleaned when cleaned.isNotEmpty) cleaned,
      ];
      if (rolling && text.length > 1) text = [text.last];
      if (text.isEmpty) continue;
      cues.add(SubtitleCue(start: start, end: end, text: text.join('\n')));
    }
    return cues;
  }

  /// `00:01:02.500` o `01:02.500` (sin horas).
  static Duration _time(String text) {
    final parts = text.replaceAll(',', '.').split(':');
    final seconds = double.parse(parts.last);
    final minutes = int.parse(parts[parts.length - 2]);
    final hours = parts.length > 2 ? int.parse(parts[0]) : 0;
    return Duration(hours: hours, minutes: minutes, milliseconds: (seconds * 1000).round());
  }

  /// La línea sin etiquetas de tiempo ni de formato y con las entidades de HTML convertidas.
  static String _clean(String line) => line
      .replaceAll(_tags, '')
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&nbsp;', ' ')
      .trim();
}
