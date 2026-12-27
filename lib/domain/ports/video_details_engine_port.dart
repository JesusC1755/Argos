import '../models/search_page.dart';
import '../models/video_details.dart';

abstract class IVideoDetailsEngine {
  /// Datos disponibles en el dispositivo, sin consultar YouTube.
  Future<VideoDetails?> cachedDetails(String videoId);

  /// Datos de la pantalla del video [videoId].
  Future<VideoDetails> details(String videoId);

  /// Página de videos relacionados que sigue a la del [token] ([VideoDetails.relatedToken] o el de la página anterior).
  Future<SearchPage> moreRelated(String token);
}
