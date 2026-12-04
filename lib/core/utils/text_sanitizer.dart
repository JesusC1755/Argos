/// Emojis y símbolos gráficos, que no aportan nada en un título ni en un nombre de archivo.
final RegExp _emojiRegex = RegExp(
  r'[\u{1F600}-\u{1F64F}' // Emoticons
  r'\u{1F300}-\u{1F5FF}' // Misc Symbols and Pictographs
  r'\u{1F680}-\u{1F6FF}' // Transport and Map
  r'\u{1F1E0}-\u{1F1FF}' // Flags
  r'\u{1F900}-\u{1F9FF}' // Supplemental Symbols and Pictographs
  r'\u{1FA70}-\u{1FAFF}' // Symbols and Pictographs Extended-A
  r'\u{1F780}-\u{1F7FF}' // Geometric Shapes Extended
  r'\u{2600}-\u{26FF}' // Misc Symbols
  r'\u{2700}-\u{27BF}' // Dingbats
  r'\u{2300}-\u{23FF}' // Misc Technical
  r'\u{2B50}\u{2B55}' // Stars, circles
  r'\u{25AA}-\u{25FE}' // Geometric shapes
  r'\u{2934}\u{2935}' // Arrows
  r'\u{200D}' // ZWJ
  r'\u{FE00}-\u{FE0F}' // Variation selectors
  r'\u{E0020}-\u{E007F}' // Tags
  r'\u{20E3}' // Combining enclosing keycap
  r']+',
  unicode: true,
);

/// Limpia un título para mostrarlo: sin hashtags, emojis ni sufijo de canal (`| Canal`).
/// Si no queda nada, devuelve el título original.
String sanitizeTitle(String rawTitle) {
  var cleaned = rawTitle.trim();
  cleaned = cleaned.replaceAll(RegExp(r'#[\wÀ-ſ\d_]+', caseSensitive: false), '');
  cleaned = cleaned.replaceAll(_emojiRegex, '');
  cleaned = cleaned.replaceFirst(RegExp(r'\s*[|｜]\s*[\w\s\.\-_]{1,30}\s*$', caseSensitive: false), '');
  cleaned = cleaned.replaceAll(RegExp(r'\s+'), ' ').trim();
  cleaned = cleaned.replaceAll(RegExp(r'^[|｜\s]+|[|｜\s]+$'), '').trim();
  return cleaned.isNotEmpty ? cleaned : rawTitle;
}

/// Limpia un título para usarlo como nombre de archivo.
String sanitizeFilename(String title, {int maxLength = 160}) {
  var safe = title.replaceAll(_emojiRegex, '');
  safe = safe.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '_');
  safe = safe.replaceAll(RegExp(r'\s+'), ' ').trim();
  safe = safe.replaceAll(RegExp(r'[. ]+$'), '');
  if (safe.length > maxLength) {
    safe = safe.substring(0, maxLength).trim();
  }
  return safe.isNotEmpty ? safe : 'video';
}
