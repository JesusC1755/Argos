import '../models/channel_info.dart';
import '../models/search_page.dart';

/// YouTube dice que el canal ya no existe o no está disponible (borrado o cerrado).
class ChannelUnavailableException implements Exception {
  final String channelId;

  const ChannelUnavailableException(this.channelId);

  @override
  String toString() => 'El canal $channelId ya no está disponible en YouTube';
}

abstract class IChannelEngine {
  /// Cabecera y primera página de videos del canal [channelId]. Lanza [ChannelUnavailableException]
  /// si el canal ya no existe.
  Future<ChannelPage> videos(String channelId);

  /// Página siguiente de videos de [channel], con el [token] de la anterior.
  Future<SearchPage> more(String token, ChannelInfo channel);
}
