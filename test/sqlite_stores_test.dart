import 'dart:io';

import 'package:argos/domain/models/channel_info.dart';
import 'package:argos/domain/models/video_summary.dart';
import 'package:argos/domain/models/watch_entry.dart';
import 'package:argos/domain/ports/home_feed_store_port.dart';
import 'package:argos/infrastructure/storage/argos_database.dart';
import 'package:argos/infrastructure/storage/sqlite_home_feed_store.dart';
import 'package:argos/infrastructure/storage/sqlite_subscription_store.dart';
import 'package:argos/infrastructure/storage/sqlite_watch_history_store.dart';
import 'package:argos/infrastructure/storage/video_page_cache.dart';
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

  test('la caché restaura cada sección tras reabrir la base y caduca sin renovar su fecha', () async {
    final directory = await Directory.systemTemp.createTemp('argos-video-page-');
    addTearDown(() => directory.delete(recursive: true));
    final path = '${directory.path}/argos.db';
    var now = DateTime(2026, 12, 26, 12);
    final first = await ArgosDatabase.open(path: path);
    final cache = VideoPageCache(first, now: () => now);
    await cache.write('video-a', VideoPageSection.details, {'channel': 'Canal A'});
    await cache.write('video-a', VideoPageSection.firstComments, {'text': 'Comentario A'});
    await cache.write('video-b', VideoPageSection.details, {'channel': 'Canal B'});
    await first.close();

    final reopened = await ArgosDatabase.open(path: path);
    addTearDown(reopened.close);
    final restored = VideoPageCache(reopened, now: () => now);
    now = now.add(const Duration(hours: 2));
    expect(await restored.read('video-a', VideoPageSection.details), {'channel': 'Canal A'});
    expect(await restored.read('video-a', VideoPageSection.firstComments), {'text': 'Comentario A'});
    expect(await restored.read('video-b', VideoPageSection.firstComments), isNull);

    now = now.add(const Duration(hours: 1));
    expect(await restored.read('video-a', VideoPageSection.details), isNull);
    expect(await restored.read('video-a', VideoPageSection.firstComments), isNull);
  });

  test('Inicio conserva el orden, las tarjetas y la fecha al reabrir la base', () async {
    final directory = await Directory.systemTemp.createTemp('argos-home-feed-');
    addTearDown(() => directory.delete(recursive: true));
    final path = '${directory.path}/argos.db';
    final refreshedAt = DateTime(2026, 12, 26, 12);
    const firstVideo = VideoSummary(
      id: 'b',
      title: 'Video B',
      channel: 'Canal',
      channelId: 'UC1',
      duration: Duration(milliseconds: 8300),
      viewsText: '1 mil vistas',
      publishedText: 'hace 3 horas',
      thumbnailUrl: 'https://example.com/b.jpg',
    );
    final first = await ArgosDatabase.open(path: path);
    await SqliteHomeFeedStore(first).replace(HomeFeedSnapshot(refreshedAt: refreshedAt, items: [firstVideo, video('a')]));
    await first.close();

    final reopened = await ArgosDatabase.open(path: path);
    addTearDown(reopened.close);
    final store = SqliteHomeFeedStore(reopened);
    final saved = (await store.read())!;
    expect(saved.items.map((item) => item.id), ['b', 'a']);
    expect(saved.refreshedAt, refreshedAt);
    final restored = saved.items.first;
    expect(restored.title, firstVideo.title);
    expect(restored.channel, firstVideo.channel);
    expect(restored.channelId, firstVideo.channelId);
    expect(restored.duration, firstVideo.duration);
    expect(restored.viewsText, firstVideo.viewsText);
    expect(restored.publishedText, firstVideo.publishedText);
    expect(restored.thumbnailUrl, firstVideo.thumbnailUrl);

    final later = refreshedAt.add(const Duration(minutes: 30));
    await store.replace(HomeFeedSnapshot(refreshedAt: later, items: [video('c')]));
    final latest = (await store.read())!;
    expect(latest.items.map((item) => item.id), ['c']);
    expect(latest.refreshedAt, later);
  });

  test('actualizar la base anterior permite guardar la caché y conserva suscripciones e historial', () async {
    final directory = await Directory.systemTemp.createTemp('argos-existing-db-');
    addTearDown(() => directory.delete(recursive: true));
    final path = '${directory.path}/argos.db';
    final original = await openDatabase(path, version: 1, onCreate: (db, _) async {
      await db.execute('CREATE TABLE subscriptions (channel_id TEXT PRIMARY KEY, name TEXT NOT NULL)');
      await db.execute('CREATE TABLE watch_history (video_id TEXT PRIMARY KEY, position_s INTEGER NOT NULL)');
    });
    await original.insert('subscriptions', {'channel_id': 'UC1', 'name': 'Canal'});
    await original.insert('watch_history', {'video_id': 'video-a', 'position_s': 120});
    await original.close();

    final upgraded = await ArgosDatabase.open(path: path);
    addTearDown(upgraded.close);
    expect(await upgraded.query('subscriptions'), [{'channel_id': 'UC1', 'name': 'Canal'}]);
    expect(await upgraded.query('watch_history'), [{'video_id': 'video-a', 'position_s': 120}]);
    expect(await SqliteHomeFeedStore(upgraded).read(), isNull);
    final cache = VideoPageCache(upgraded);
    await cache.write('video-a', VideoPageSection.details, {'channel': 'Canal'});
    expect(await cache.read('video-a', VideoPageSection.details), {'channel': 'Canal'});
  });
}
