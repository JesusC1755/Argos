import 'video_summary.dart';

/// Un video del historial y el punto donde se dejó.
class WatchEntry {
  /// Se reanuda solo si ya se vio más de esto…
  static const Duration minWatched = Duration(seconds: 10);

  /// …y quedan más de esto por ver.
  static const Duration minRemaining = Duration(seconds: 15);

  final VideoSummary video;
  final Duration position;
  final DateTime watchedAt;

  const WatchEntry({required this.video, required this.position, required this.watchedAt});

  /// Parte vista del video, de 0 a 1.
  double get progress {
    final total = video.duration.inSeconds;
    return total == 0 ? 0 : (position.inSeconds / total).clamp(0.0, 1.0);
  }

  /// Posición desde la que seguir al reabrirlo; null si casi no se vio o ya se terminó.
  Duration? get resumeAt => position > minWatched && video.duration - position > minRemaining ? position : null;

  WatchEntry copyWith({Duration? position, DateTime? watchedAt}) =>
      WatchEntry(video: video, position: position ?? this.position, watchedAt: watchedAt ?? this.watchedAt);
}
