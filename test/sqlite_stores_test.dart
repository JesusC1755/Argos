import 'package:argos/domain/models/channel_info.dart';
import 'package:argos/domain/models/watch_entry.dart';
import 'package:argos/infrastructure/storage/argos_database.dart';
import 'package:argos/infrastructure/storage/sqlite_subscription_store.dart';
import 'package:argos/infrastructure/storage/sqlite_watch_history_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fakes.dart';

void main() {
  late Database db;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async => db = await ArgosDatabase.open(path: inMemoryDatabasePath));
  tearDown(() => db.close());

  test('suscripciones: guarda, ordena por nombre sin importar mayúsculas y quita', () async {
    final store = SqliteSubscriptionStore(db);
    await store.add(const ChannelInfo(id: '2', name: 'beta', avatarUrl: 'https://a/2'));
    await store.add(const ChannelInfo(id: '1', name: 'Alfa'));
    await store.add(const ChannelInfo(id: '2', name: 'Beta nuevo'));

    final all = await store.all();
    expect(all.map((c) => c.name), ['Alfa', 'Beta nuevo']);
    expect(all.last.avatarUrl, isNull);

    await store.remove('1');
    expect((await store.all()).map((c) => c.id), ['2']);
  });

  test('historial: guarda con posición, reemplaza el mismo video y ordena por fecha', () async {
    final store = SqliteWatchHistoryStore(db);
    WatchEntry entry(String id, int minute, {Duration position = Duration.zero}) =>
        WatchEntry(video: video(id, channelId: 'UC1'), position: position, watchedAt: DateTime(2026, 12, 1, 10, minute));

    await store.upsert(entry('a', 1));
    await store.upsert(entry('b', 2));
    await store.upsert(entry('a', 3, position: const Duration(minutes: 4)));

    final all = await store.all();
    expect(all.map((e) => e.video.id), ['a', 'b']);
    expect(all.first.position, const Duration(minutes: 4));
    expect(all.first.video.channelId, 'UC1');
    expect(all.first.video.duration, const Duration(minutes: 10));

    await store.remove('b');
    expect((await store.all()).map((e) => e.video.id), ['a']);
    await store.clear();
    expect(await store.all(), isEmpty);
  });
}
