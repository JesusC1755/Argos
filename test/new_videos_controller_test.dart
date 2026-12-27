import 'package:argos/domain/models/channel_info.dart';
import 'package:argos/presentation/controllers/feed_controller.dart';
import 'package:argos/presentation/controllers/new_videos_controller.dart';
import 'package:argos/presentation/controllers/subscriptions_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

const _a = ChannelInfo(id: 'A', name: 'A');

void main() {
  late FakeChannelEngine engine;
  late SubscriptionsController subscriptions;
  late FeedController feed;
  late NewVideosController newVideos;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    engine = FakeChannelEngine()..videosByChannel['A'] = [video('a2', channelId: 'A'), video('a1', channelId: 'A')];
    subscriptions = SubscriptionsController(store: FakeSubscriptionStore());
    feed = FeedController(engine: engine, subscriptions: subscriptions);
    newVideos = NewVideosController(feed: feed);
    await newVideos.load();
    await feed.start();
  });

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('un canal recién cargado no tiene novedades: se toma como punto de partida', () async {
    await subscriptions.subscribe(_a);
    await settle();
    expect(newVideos.hasNew('A'), isFalse);
  });

  test('un video más nuevo que el visto enciende el punto, y verlo lo apaga', () async {
    await subscriptions.subscribe(_a);
    await settle();
    engine.videosByChannel['A'] = [video('a3', channelId: 'A'), video('a2', channelId: 'A')];
    await feed.refresh();
    expect(newVideos.hasNew('A'), isTrue);

    newVideos.markSeen('A');
    expect(newVideos.hasNew('A'), isFalse);
  });

  test('recuerda lo visto al reabrir la app', () async {
    await subscriptions.subscribe(_a);
    await settle();
    engine.videosByChannel['A'] = [video('a3', channelId: 'A'), video('a2', channelId: 'A')];
    await feed.refresh();
    await settle();

    final reopened = NewVideosController(feed: feed);
    await reopened.load();
    expect(reopened.hasNew('A'), isTrue);
  });

  test('los canales cargados antes de leer lo guardado no pisan lo visto', () async {
    newVideos.dispose();
    SharedPreferences.setMockInitialValues({'last_seen_videos': '{"A":"a1"}'});
    final reopened = NewVideosController(feed: feed);
    await subscriptions.subscribe(_a);
    await settle();
    await reopened.load();
    expect(reopened.hasNew('A'), isTrue);
  });
}
