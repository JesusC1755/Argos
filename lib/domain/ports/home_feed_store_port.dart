import '../models/video_summary.dart';

/// Última lista disponible en Inicio y fecha de su actualización.
class HomeFeedSnapshot {
  final DateTime refreshedAt;
  final List<VideoSummary> items;

  const HomeFeedSnapshot({required this.refreshedAt, required this.items});
}

abstract class IHomeFeedStore {
  Future<HomeFeedSnapshot?> read();
  Future<void> replace(HomeFeedSnapshot snapshot);
}
