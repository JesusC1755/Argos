import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/models/video_summary.dart';
import 'now_playing_controller.dart';
import 'video_details_controller.dart';

/// A qué video ir desde el que suena: «anterior» es el visto justo antes y «siguiente» el primer
/// recomendado por YouTube que aún no se ha visto. Con el autoplay activo, al terminar un video
/// pasa solo al siguiente.
class PlaybackQueueController extends ChangeNotifier {
  static const String _autoplayKey = 'autoplay';

  final NowPlayingController _nowPlaying;
  final VideoDetailsController _details;

  PlaybackQueueController({required NowPlayingController nowPlaying, required VideoDetailsController videoDetails})
      : _nowPlaying = nowPlaying,
        _details = videoDetails {
    _nowPlaying.addListener(notifyListeners);
    _details.addListener(notifyListeners);
    _nowPlaying.player.addListener(_onPlayerChanged);
  }

  bool _autoplay = true;
  bool _wasEnded = false;

  /// Al terminar un video, pasar solo al siguiente.
  bool get autoplay => _autoplay;

  bool get canGoPrevious => _nowPlaying.canGoPrevious;

  /// El siguiente video; null mientras llegan los recomendados, si fallan o si ya se vieron todos.
  VideoSummary? get nextVideo {
    final related = _details.details?.related ?? const <VideoSummary>[];
    return related.where((video) => !_nowPlaying.hasSeen(video.id)).firstOrNull;
  }

  bool get canGoNext => nextVideo != null;

  Future<void> load() async {
    _autoplay = (await SharedPreferences.getInstance()).getBool(_autoplayKey) ?? true;
    notifyListeners();
  }

  Future<void> setAutoplay(bool enabled) async {
    _autoplay = enabled;
    notifyListeners();
    await (await SharedPreferences.getInstance()).setBool(_autoplayKey, enabled);
  }

  Future<void> next() async {
    final video = nextVideo;
    if (video != null) await _nowPlaying.open(video);
  }

  Future<void> previous() => _nowPlaying.openPrevious();

  /// Pasa al siguiente solo en el momento en que el video llega al final, no mientras se queda ahí.
  void _onPlayerChanged() {
    final ended = _nowPlaying.player.state.isEnded;
    final justEnded = ended && !_wasEnded;
    _wasEnded = ended;
    if (justEnded && _autoplay && !_nowPlaying.isPreparing && !_nowPlaying.verificationPending) next();
  }

  @override
  void dispose() {
    _nowPlaying.removeListener(notifyListeners);
    _details.removeListener(notifyListeners);
    _nowPlaying.player.removeListener(_onPlayerChanged);
    super.dispose();
  }
}
