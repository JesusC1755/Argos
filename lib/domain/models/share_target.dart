import 'dart:typed_data';

/// Una app a la que se puede enviar un enlace desde el menú de compartir.
class ShareTarget {
  /// Identifica la actividad destino; solo lo entiende el lado nativo.
  final String id;
  final String label;

  /// Icono de la app como PNG.
  final Uint8List icon;

  const ShareTarget({required this.id, required this.label, required this.icon});

  /// Paquete de la app: el id es `paquete/Actividad`.
  String get packageName => id.split('/').first;

  /// Mensajería y redes sociales, en el orden en que se ofrecen primero.
  static const List<String> _priority = [
    'com.whatsapp',
    'com.whatsapp.w4b',
    'org.telegram.messenger',
    'org.telegram.messenger.web',
    'org.thunderdog.challegram',
    'com.facebook.katana',
    'com.facebook.orca',
    'com.instagram.android',
    'com.instagram.barcelona',
    'com.twitter.android',
    'com.snapchat.android',
    'com.zhiliaoapp.musically',
    'com.ss.android.ugc.trill',
    'com.discord',
    'com.reddit.frontpage',
    'org.thoughtcrime.securesms',
    'com.linkedin.android',
    'com.pinterest',
  ];

  /// [targets] con las redes sociales y la mensajería primero; el resto conserva su orden.
  static List<ShareTarget> prioritized(List<ShareTarget> targets) {
    int rank(ShareTarget target) {
      final index = _priority.indexOf(target.packageName);
      return index < 0 ? _priority.length : index;
    }

    // `sort` no es estable: se desempata con la posición original.
    final indexed = targets.indexed.toList()
      ..sort((a, b) => rank(a.$2) != rank(b.$2) ? rank(a.$2) - rank(b.$2) : a.$1 - b.$1);
    return [for (final (_, target) in indexed) target];
  }
}
