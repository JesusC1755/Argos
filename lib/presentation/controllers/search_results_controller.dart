import '../../core/logging/app_logger.dart';
import '../../core/utils/query_channel_matcher.dart';
import '../../domain/models/channel_info.dart';
import '../../domain/models/search_page.dart';
import '../../domain/models/video_summary.dart';
import '../../domain/ports/channel_engine_port.dart';
import '../../domain/ports/search_engine_port.dart';
import 'paged_videos_controller.dart';

/// Resultados de una búsqueda con paginación y, si se busca a un artista o creador, su canal.
class SearchResultsController extends PagedVideosController {
  final ISearchEngine _engine;
  final IChannelEngine _channels;

  SearchResultsController({required ISearchEngine engine, required IChannelEngine channels})
      : _engine = engine,
        _channels = channels;

  String _query = '';
  ChannelInfo? _featuredChannel;

  /// Para descartar el canal que llega tarde de una búsqueda que ya se reemplazó por otra.
  int _searchId = 0;

  String get query => _query;

  /// El canal del que habla la búsqueda; null si no hay o aún se está pidiendo.
  ChannelInfo? get featuredChannel => _featuredChannel;

  Future<void> search(String query) {
    final text = query.trim();
    if (text.isEmpty) return Future.value();
    _query = text;
    _searchId++;
    _featuredChannel = null;
    return loadFirst(() => _engine.search(text), failure: 'No se pudo buscar');
  }

  /// YouTube destaca el canal solo cuando se busca su nombre y nada más. Si no lo hizo, se mira si
  /// lo escrito nombra al canal de alguno de los primeros resultados («shakira dai dai»).
  @override
  void onFirstPage(SearchPage page) {
    _featuredChannel = page.featuredChannel;
    if (_featuredChannel == null) _inferChannel(page.items);
  }

  /// Pide los datos del canal deducido y lo muestra cuando llegan; la lista no espera por él.
  Future<void> _inferChannel(List<VideoSummary> items) async {
    final channelId = QueryChannelMatcher.find(_query, items)?.channelId;
    if (channelId == null) return;
    final searchId = _searchId;
    try {
      final channel = (await _channels.videos(channelId)).info;
      if (searchId != _searchId) return;
      _featuredChannel = channel;
      notifyListeners();
    } catch (e, st) {
      talker.error('No se pudo cargar el canal de la búsqueda', e, st);
    }
  }

  @override
  Future<SearchPage> fetchMore(String token) => _engine.more(token);
}
