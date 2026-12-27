import 'dart:async';

import 'package:argos/domain/models/channel_info.dart';
import 'package:argos/domain/models/search_page.dart';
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

  setUp(() async {
    engine = FakeChannelEngine()
      ..videosByChannel['A'] = [video('a1', published: 'hace 3 días'), video('a2', published: 'hace 2 semanas')]
      ..videosByChannel['B'] = [video('b1', published: 'hace 5 horas'), video('b2', published: 'hace 1 mes')]
      ..videosByChannel['C'] = [video('c1', published: 'hace 1 día')];
    subscriptions = SubscriptionsController(store: FakeSubscriptionStore());
    feed = FeedController(engine: engine, subscriptions: subscriptions);
    await feed.start();
  });

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('las suscripciones guardadas solo se consultan al activar el feed', () async {
    feed.dispose();
    feed = FeedController(engine: engine, subscriptions: subscriptions);

    await subscriptions.subscribe(_a);
    await settle();
    expect(engine.requested, isEmpty);

    await feed.start();
    await feed.start();
    expect(engine.requested, ['A']);
    expect(feed.items.map((video) => video.id), ['a1', 'a2']);
  });

  test('una pausa deja pendientes los canales que aún no se solicitaron', () async {
    feed.dispose();
    var paused = false;
    feed = FeedController(engine: engine, subscriptions: subscriptions, automaticRequestsPaused: () => paused);
    final channels = [for (var i = 0; i < 6; i++) ChannelInfo(id: 'P$i', name: 'P$i')];
    for (final channel in channels) {
      engine.videosByChannel[channel.id] = [video(channel.id)];
      engine.gates[channel.id] = Completer<ChannelPage>();
    }
    await subscriptions.importChannels(channels);
    final loading = feed.start();
    expect(engine.requested, hasLength(4));

    paused = true;
    for (final channel in channels.take(4)) {
      engine.gates.remove(channel.id)!.complete(ChannelPage(info: channel, page: SearchPage(items: [video(channel.id)])));
    }
    await loading;
    await feed.start();
    expect(engine.requested, hasLength(4));
    expect(feed.items, hasLength(4));

    paused = false;
    engine.gates.clear();
    await feed.start();
    expect(engine.requested, channels.map((channel) => channel.id));
    expect(feed.items, hasLength(6));
  });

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

  test('completar el avatar de un canal no vuelve a pedir los que aún esperan en la cola', () async {
    // Más canales que peticiones en paralelo: los últimos esperan mientras los primeros ya completan su avatar.
    final many = [for (var i = 0; i < 9; i++) ChannelInfo(id: 'Y$i', name: 'Y$i')];
    for (final channel in many) {
      engine.videosByChannel[channel.id] = [video('v${channel.id}')];
      engine.infoByChannel[channel.id] = ChannelInfo(id: channel.id, name: channel.name, avatarUrl: 'https://a/${channel.id}.jpg');
    }
    await subscriptions.importChannels(many);
    for (var i = 0; i < 10; i++) {
      await settle();
    }
    expect(engine.requested, hasLength(9));
    expect(subscriptions.channels.every((c) => c.avatarUrl != null), isTrue);
  });

  test('con muchos canales las novedades se publican por tandas', () async {
    final many = [for (var i = 0; i < 25; i++) ChannelInfo(id: 'X$i', name: 'X$i')];
    for (final channel in many) {
      engine.videosByChannel[channel.id] = [video('v${channel.id}')];
    }
    final sizes = <int>[];
    feed.addListener(() => sizes.add(feed.items.length));
    await subscriptions.importChannels(many);
    for (var i = 0; i < 10; i++) {
      await settle();
    }
    expect(feed.items, hasLength(25));
    // Antes de acabar ya hubo publicaciones parciales.
    expect(sizes.where((n) => n > 0 && n < 25), isNotEmpty);
  });

  group('canales que ya no existen', () {
    setUp(() {
      engine.gone.add('A');
    });

    test('no cuentan como fallo y se pueden consultar aparte', () async {
      await subscriptions.subscribe(_a);
      await subscriptions.subscribe(_b);
      await settle();
      expect(feed.failedChannels, 0);
      expect(feed.unavailableChannels.map((c) => c.id), ['A']);
      expect(feed.items.map((v) => v.id), ['b1', 'b2']);
    });

    test('no se vuelven a pedir al cambiar las suscripciones', () async {
      await subscriptions.subscribe(_a);
      await settle();
      engine.requested.clear();
      await subscriptions.subscribe(_c);
      await settle();
      expect(engine.requested, ['C']);
    });

    test('actualizar los vuelve a probar', () async {
      await subscriptions.subscribe(_a);
      await settle();
      engine.gone.clear();
      engine.videosByChannel['A'] = [video('a1')];
      await feed.refresh();
      expect(feed.unavailableChannels, isEmpty);
      expect(feed.items.map((v) => v.id), ['a1']);
    });

    test('quitarlos anula esas suscripciones y deja las demás', () async {
      await subscriptions.subscribe(_a);
      await subscriptions.subscribe(_b);
      await settle();
      await feed.removeUnavailable();
      expect(subscriptions.channels.map((c) => c.id), ['B']);
      expect(feed.unavailableChannels, isEmpty);
    });

    test('un fallo normal sigue contando como fallo, no como borrado', () async {
      engine.gone.clear();
      engine.videosByChannel.remove('A');
      await subscriptions.subscribe(_a);
      await settle();
      expect(feed.failedChannels, 1);
      expect(feed.unavailableChannels, isEmpty);
    });
  });
}
