/// Resultado de validar un enlace de YouTube.
class YouTubeUrlResult {
  final bool isValid;

  /// Enlace sin parámetros de seguimiento ni de lista (solo el video y, si hay, el minuto `t`).
  final String? cleanUrl;
  final String? errorMessage;

  const YouTubeUrlResult.valid(String this.cleanUrl)
      : isValid = true,
        errorMessage = null;

  const YouTubeUrlResult.invalid(String this.errorMessage)
      : isValid = false,
        cleanUrl = null;
}

/// Valida y limpia enlaces de video de YouTube (`watch`, `youtu.be`, Shorts, `live`, `embed`).
class YouTubeUrl {
  /// Valida [input]; si es texto compartido (`Título https://…`) usa solo el enlace.
  static YouTubeUrlResult validate(String? input) {
    if (input == null || input.trim().isEmpty) {
      return const YouTubeUrlResult.invalid('Ingresa o pega el enlace de un video.');
    }
    final trimmed = RegExp(r'https?://\S+').firstMatch(input)?.group(0) ?? input.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri == null || (!uri.isScheme('http') && !uri.isScheme('https')) || uri.host.isEmpty) {
      return const YouTubeUrlResult.invalid(
        'El texto ingresado no es una dirección web válida (debe comenzar con https:// o http://).',
      );
    }

    final host = uri.host.toLowerCase().replaceAll(RegExp(r'^www\.'), '');
    if (host != 'youtu.be' && host != 'youtube.com' && !host.endsWith('.youtube.com')) {
      return YouTubeUrlResult.invalid('Este enlace ($host) no es de YouTube.');
    }
    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    final time = uri.queryParameters['t'];

    // youtu.be/<id>
    if (host == 'youtu.be') {
      if (segments.isEmpty) {
        return const YouTubeUrlResult.invalid('El enlace corto youtu.be no contiene un ID de video válido.');
      }
      return YouTubeUrlResult.valid(_withTime('https://youtu.be/${segments.first}', time, '?t='));
    }

    final first = segments.isEmpty ? '' : segments.first;

    // /watch?v=<id>
    if (first == 'watch') {
      final id = uri.queryParameters['v']?.trim() ?? '';
      if (id.isEmpty) {
        return const YouTubeUrlResult.invalid('El enlace de YouTube no contiene el parámetro del video (?v=...).');
      }
      return YouTubeUrlResult.valid(_withTime('https://www.youtube.com/watch?v=$id', time, '&t='));
    }

    // /shorts/<id>, /live/<id>, /embed/<id>, /v/<id>
    if (const {'shorts', 'live', 'embed', 'v'}.contains(first)) {
      if (segments.length < 2) {
        return YouTubeUrlResult.invalid('El enlace de YouTube ($first) no contiene un ID de video válido.');
      }
      final id = segments[1];
      return YouTubeUrlResult.valid(
        first == 'shorts' ? 'https://www.youtube.com/shorts/$id' : 'https://www.youtube.com/watch?v=$id',
      );
    }

    if (segments.isEmpty) {
      return const YouTubeUrlResult.invalid(
        'El enlace apunta a la página principal de YouTube. Ingresa el enlace de un video o Short.',
      );
    }
    if (first == 'playlist') {
      return const YouTubeUrlResult.invalid(
        'El enlace apunta a una lista de reproducción. Ingresa el enlace de un video individual.',
      );
    }
    if (const {'channel', 'c', 'user'}.contains(first) || first.startsWith('@')) {
      return const YouTubeUrlResult.invalid('El enlace apunta a un canal o perfil, no a un video descargable.');
    }
    return const YouTubeUrlResult.invalid(
      'No se reconoció un video en este enlace de YouTube. Debe ser /watch?v=... o /shorts/...',
    );
  }

  static String _withTime(String url, String? time, String separator) => time == null ? url : '$url$separator$time';
}
