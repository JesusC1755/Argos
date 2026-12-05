import 'package:sqflite/sqflite.dart';

import '../../domain/models/video_summary.dart';
import '../../domain/models/watch_entry.dart';
import '../../domain/ports/watch_history_store_port.dart';

class SqliteWatchHistoryStore implements IWatchHistoryStore {
  final Database _db;

  SqliteWatchHistoryStore(this._db);

  @override
  Future<List<WatchEntry>> all() async {
    final rows = await _db.query('watch_history', orderBy: 'watched_at DESC');
    return [for (final row in rows) _toEntry(row)];
  }

  @override
  Future<void> upsert(WatchEntry entry) async {
    final video = entry.video;
    await _db.insert(
      'watch_history',
      {
        'video_id': video.id,
        'title': video.title,
        'channel': video.channel,
        'channel_id': video.channelId,
        'duration_s': video.duration.inSeconds,
        'thumbnail_url': video.thumbnailUrl,
        'position_s': entry.position.inSeconds,
        'watched_at': entry.watchedAt.millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> remove(String videoId) => _db.delete('watch_history', where: 'video_id = ?', whereArgs: [videoId]);

  @override
  Future<void> clear() => _db.delete('watch_history');

  WatchEntry _toEntry(Map<String, Object?> row) => WatchEntry(
        video: VideoSummary(
          id: row['video_id'] as String,
          title: row['title'] as String,
          channel: row['channel'] as String,
          channelId: row['channel_id'] as String?,
          duration: Duration(seconds: row['duration_s'] as int),
          thumbnailUrl: row['thumbnail_url'] as String?,
        ),
        position: Duration(seconds: row['position_s'] as int),
        watchedAt: DateTime.fromMillisecondsSinceEpoch(row['watched_at'] as int),
      );
}
