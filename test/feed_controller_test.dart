import 'package:argos/domain/models/channel_info.dart';
import 'package:argos/presentation/controllers/feed_controller.dart';
import 'package:argos/presentation/controllers/subscriptions_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

const _a = ChannelInfo(id: 'A', name: 'A');
const _b = ChannelInfo(id: 'B', name: 'B');
const _c = ChannelInfo(id: 'C', name: 'C');

void main() {
  late FakeChannelEngine engine;
  late SubscriptionsController subscriptions;
  late FeedController feed;

  setUp(() {
    engine = FakeChannelEngine()
      ..videosByChannel['A'] = [video('a1', published: 'hace 3 días'), video('a2', published: 'hace 2 semanas')]
      ..videosByChannel['B'] = [video('b1', published: 'hace 5 horas'), video('b2', published: 'hace 1 mes')]
      ..videosByChannel['C'] = [video('c1', published: 'hace 1 día')];
    subscriptions = SubscriptionsController(store: FakeSubscriptionStore());
    feed = FeedController(engine: engine, subscriptions: subscriptions);
  });

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('une los videos de los canales del más nuevo al más viejo', () async {
    await subscriptions.subscribe(_a);
    await subscriptions.subscribe(_b);
    await settle();
    expect(feed.items.map((v) => v.id), ['b1', 'a1', 'a2', 'b2']);
    expect(feed.isLoading, isFalse);
  });

  test('un canal que falla no tumba el resto y se cuenta', () async {
    engine.videosByChannel.remove('A');
    await subscriptions.subscribe(_a);
    await subscriptions.subscribe(_b);
    await settle();
    expect(feed.items.map((v) => v.id), ['b1', 'b2']);
    expect(feed.failedChannels, 1);
  });

  test('al suscribirse solo se consulta el canal nuevo', () async {
    await subscriptions.subscribe(_a);
    await settle();
    engine.requested.clear();
    await subscriptions.subscribe(_c);
    await settle();
    expect(engine.requested, ['C']);
    expect(feed.items.map((v) => v.id), ['c1', 'a1', 'a2']);
  });

  test('al anular la suscripción sus videos desaparecen sin pedir nada', () async {
    await subscriptions.subscribe(_a);
    await subscriptions.subscribe(_b);
    await settle();
    engine.requested.clear();
    await subscriptions.unsubscribe('A');
    await settle();
    expect(feed.items.map((v) => v.id), ['b1', 'b2']);
    expect(engine.requested, isEmpty);
  });

  test('los videos con fecha ilegible van al final', () async {
    engine.videosByChannel['A'] = [video('raro', published: '15 dic 2025'), video('a1', published: 'hace 3 días')];
    await subscriptions.subscribe(_a);
    await settle();
    expect(feed.items.map((v) => v.id), ['a1', 'raro']);
  });

  test('refresh vuelve a pedir todos los canales', () async {
    await subscriptions.subscribe(_a);
    await subscriptions.subscribe(_b);
    await settle();
    engine.requested.clear();
    await feed.refresh();
    expect(engine.requested.toSet(), {'A', 'B'});
  });
}
