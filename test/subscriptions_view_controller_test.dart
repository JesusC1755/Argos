import 'package:argos/domain/models/channel_info.dart';
import 'package:argos/presentation/controllers/feed_controller.dart';
import 'package:argos/presentation/controllers/new_videos_controller.dart';
import 'package:argos/presentation/controllers/subscriptions_controller.dart';
import 'package:argos/presentation/controllers/subscriptions_view_controller.dart';
import 'package:argos/presentation/controllers/watch_history_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

const _a = ChannelInfo(id: 'A', name: 'A');
const _b = ChannelInfo(id: 'B', name: 'B');

void main() {
  late SubscriptionsController subscriptions;
  late WatchHistoryController history;
  late NewVideosController newVideos;
  late SubscriptionsViewController view;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final engine = FakeChannelEngine()
      ..videosByChannel['A'] = [video('a1', published: 'hace 3 horas', channelId: 'A'), video('a2', published: 'hace 4 días', channelId: 'A')]
      ..videosByChannel['B'] = [video('b1', published: 'hace 1 día', channelId: 'B'), video('b2', published: 'Transmitido', channelId: 'B')];
    subscriptions = SubscriptionsController(store: FakeSubscriptionStore());
    final feed = FeedController(engine: engine, subscriptions: subscriptions);
    history = WatchHistoryController(store: FakeWatchHistoryStore());
    newVideos = NewVideosController(feed: feed);
    await newVideos.load();
    view = SubscriptionsViewController(feed: feed, subscriptions: subscriptions, history: history, newVideos: newVideos);
    await feed.start();
    await subscriptions.subscribe(_a);
    await subscriptions.subscribe(_b);
    await Future<void>.delayed(Duration.zero);
  });

  List<String> ids() => view.videos.map((v) => v.id).toList();

  test('sin filtros muestra todo el feed', () {
    expect(ids(), ['a1', 'b1', 'a2', 'b2']);
  });

  test('elegir un canal deja solo sus videos, y volver a tocarlo lo suelta', () {
    view.toggleChannel('A');
    expect(ids(), ['a1', 'a2']);
    view.toggleChannel('A');
    expect(ids(), ['a1', 'b1', 'a2', 'b2']);
  });

  test('cambiar de canal sin soltar el anterior elige el nuevo', () {
    view.toggleChannel('A');
    view.toggleChannel('B');
    expect(view.selectedChannelId, 'B');
  });

  test('un canal sin suscripción deja de estar elegido', () async {
    view.toggleChannel('A');
    await subscriptions.unsubscribe('A');
    expect(view.selectedChannelId, isNull);
    expect(ids(), ['b1', 'b2']);
  });

  test('Hoy deja los publicados en las últimas 24 horas', () {
    view.setFilter(SubscriptionsFilter.today);
    expect(ids(), ['a1']);
  });

  test('No vistos oculta lo que está en el historial', () async {
    await history.record(video('a1'));
    view.setFilter(SubscriptionsFilter.unwatched);
    expect(ids(), ['b1', 'a2', 'b2']);
  });

  test('Continuar viendo deja los que se dejaron a medias', () async {
    await history.savePosition(video('a2', minutes: 10), const Duration(minutes: 3));
    await history.savePosition(video('b1', minutes: 10), const Duration(seconds: 3));
    view.setFilter(SubscriptionsFilter.resume);
    expect(ids(), ['a2']);
  });

  test('elegir un canal cuenta como haber visto sus novedades', () {
    view.toggleChannel('A');
    expect(newVideos.hasNew('A'), isFalse);
  });
}
