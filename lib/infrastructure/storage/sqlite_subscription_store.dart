import 'package:sqflite/sqflite.dart';

import '../../domain/models/channel_info.dart';
import '../../domain/ports/subscription_store_port.dart';

class SqliteSubscriptionStore implements ISubscriptionStore {
  final Database _db;

  SqliteSubscriptionStore(this._db);

  @override
  Future<List<ChannelInfo>> all() async {
    final rows = await _db.query('subscriptions', orderBy: 'name COLLATE NOCASE');
    return [
      for (final row in rows)
        ChannelInfo(id: row['channel_id'] as String, name: row['name'] as String, avatarUrl: row['avatar_url'] as String?),
    ];
  }

  @override
  Future<void> add(ChannelInfo channel) async {
    await _db.insert(
      'subscriptions',
      {
        'channel_id': channel.id,
        'name': channel.name,
        'avatar_url': channel.avatarUrl,
        'subscribed_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> remove(String channelId) => _db.delete('subscriptions', where: 'channel_id = ?', whereArgs: [channelId]);
}
