import '../models/subtitle.dart';

abstract class ISubtitlesEngine {
  /// Las pistas de subtítulos del video [videoId]; vacía si no tiene.
  Future<List<SubtitleTrack>> tracks(String videoId);

  /// Los textos de [track] con su tiempo.
  Future<List<SubtitleCue>> cues(SubtitleTrack track);
}
