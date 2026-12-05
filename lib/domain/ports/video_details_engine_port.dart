import '../models/video_details.dart';

abstract class IVideoDetailsEngine {
  /// Datos de la pantalla del video [videoId].
  Future<VideoDetails> details(String videoId);
}
