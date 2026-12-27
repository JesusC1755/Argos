import 'package:sqflite/sqflite.dart';

import '../../domain/models/video_summary.dart';
import '../../domain/ports/home_feed_store_port.dart';

class SqliteHomeFeedStore implements IHomeFeedStore {
  static const _table = 'home_feed_cache';

  final Database _db;

  SqliteHomeFeedStore(this._db);

  @override
  Future<HomeFeedSnapshot?> read() async {
    final rows = await _db.query(_table, orderBy: 'position');
    if (rows.isEmpty) return null;

    return HomeFeedSnapshot(
      refreshedAt: DateTime.fromMillisecondsSinceEpoch(rows.first['refreshed_at'] as int),
      items: [
        for (final row in rows)
          VideoSummary(
            id: row['video_id'] as String,
            title: row['title'] as String,
            channel: row['channel'] as String,
            channelId: row['channel_id'] as String?,
            duration: Duration(milliseconds: row['duration_ms'] as int),
            viewsText: row['views_text'] as String?,
            publishedText: row['published_text'] as String?,
            thumbnailUrl: row['thumbnail_url'] as String?,
          ),
      ],
    );
  }

  @override
  Future<void> replace(HomeFeedSnapshot snapshot) async {
    final refreshedAt = snapshot.refreshedAt.millisecondsSinceEpoch;
    await _db.transaction((txn) async {
      final batch = txn.batch()..delete(_table);
      for (final (position, video) in snapshot.items.indexed) {
        batch.insert(_table, {
          'position': position,
          'refreshed_at': refreshedAt,
          'video_id': video.id,
          'title': video.title,
          'channel': video.channel,
          'channel_id': video.channelId,
          'duration_ms': video.duration.inMilliseconds,
          'views_text': video.viewsText,
          'published_text': video.publishedText,
          'thumbnail_url': video.thumbnailUrl,
        });
      }
      await batch.commit(noResult: true);
    });
  }
}
