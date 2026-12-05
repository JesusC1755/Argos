import '../../domain/models/channel_info.dart';
import '../../domain/models/search_page.dart';
import '../../domain/ports/channel_engine_port.dart';
import 'paged_videos_controller.dart';

/// Cabecera y videos de un canal, con paginación.
class ChannelController extends PagedVideosController {
  final IChannelEngine _engine;
  final String channelId;

  ChannelController({required IChannelEngine engine, required this.channelId}) : _engine = engine;

  ChannelInfo? _info;

  /// Cabecera del canal; null hasta que carga.
  ChannelInfo? get info => _info;

  Future<void> load() => loadFirst(() async {
        final channel = await _engine.videos(channelId);
        _info = channel.info;
        return channel.page;
      }, failure: 'No se pudo abrir el canal');

  @override
  Future<SearchPage> fetchMore(String token) => _engine.more(token, _info!);
}
