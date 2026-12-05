import 'search_page.dart';

/// Cabecera de un canal.
class ChannelInfo {
  final String id;
  final String name;
  final String? avatarUrl;

  /// Por ejemplo `@elcantantedelghetto`.
  final String? handle;

  /// Texto de YouTube ya localizado, p. ej. `4,78 M de suscriptores`.
  final String? subscribersText;

  const ChannelInfo({required this.id, required this.name, this.avatarUrl, this.handle, this.subscribersText});
}

/// Primera respuesta de un canal: su cabecera y la primera página de videos.
class ChannelPage {
  final ChannelInfo info;
  final SearchPage page;

  const ChannelPage({required this.info, required this.page});
}
