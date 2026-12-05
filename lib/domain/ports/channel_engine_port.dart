import '../models/channel_info.dart';
import '../models/search_page.dart';

abstract class IChannelEngine {
  /// Cabecera y primera página de videos del canal [channelId].
  Future<ChannelPage> videos(String channelId);

  /// Página siguiente de videos de [channel], con el [token] de la anterior.
  Future<SearchPage> more(String token, ChannelInfo channel);
}
