import 'dart:io';

import 'package:argos/domain/models/channel_info.dart';
import 'package:argos/presentation/controllers/subscriptions_controller.dart';
import 'package:argos/presentation/controllers/subscriptions_import_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

void main() {
  late FakeFilePicker picker;
  late FakeSubscriptionStore store;
  late SubscriptionsController subscriptions;
  late SubscriptionsImportController import;
  final csv = File('test/fixtures/takeout_subscriptions_en.csv').readAsStringSync();

  setUp(() async {
    picker = FakeFilePicker();
    store = FakeSubscriptionStore();
    subscriptions = SubscriptionsController(store: store);
    await subscriptions.load();
    import = SubscriptionsImportController(picker: picker, subscriptions: subscriptions);
  });

  test('añade los canales del archivo y cuenta cuántos', () async {
    picker.text = csv;
    final result = await import.run();
    expect(result.status, ImportStatus.done);
    expect(result.counts!.added, 4);
    expect(result.counts!.alreadyThere, 0);
    expect(subscriptions.channels, hasLength(4));
    expect(subscriptions.isSubscribed('UCX6OQ3DkcsbYNE6H8uQQuVA'), isTrue);
  });

  test('los que ya estaban no se tocan y se cuentan aparte', () async {
    await subscriptions.subscribe(const ChannelInfo(id: 'UCX6OQ3DkcsbYNE6H8uQQuVA', name: 'Mi nombre', avatarUrl: 'https://a/x.jpg'));
    picker.text = csv;
    final result = await import.run();
    expect(result.counts!.added, 3);
    expect(result.counts!.alreadyThere, 1);
    expect(subscriptions.channels.firstWhere((c) => c.id == 'UCX6OQ3DkcsbYNE6H8uQQuVA').avatarUrl, 'https://a/x.jpg');
  });

  test('importar dos veces no duplica', () async {
    picker.text = csv;
    await import.run();
    final second = await import.run();
    expect(second.counts!.added, 0);
    expect(second.counts!.alreadyThere, 4);
    expect(subscriptions.channels, hasLength(4));
  });

  test('si se cancela no cambia nada', () async {
    final result = await import.run();
    expect(result.status, ImportStatus.cancelled);
    expect(subscriptions.channels, isEmpty);
  });

  test('un archivo que no es de Takeout da error y no cambia nada', () async {
    picker.text = 'nombre,edad\nAna,3\n';
    final result = await import.run();
    expect(result.status, ImportStatus.notTakeout);
    expect(subscriptions.channels, isEmpty);
  });

  test('si no se puede leer el archivo lo dice', () async {
    picker.failure = Exception('sin acceso');
    final result = await import.run();
    expect(result.status, ImportStatus.unreadable);
    expect(import.isImporting, isFalse);
  });

  test('avisa mientras importa y al terminar', () async {
    picker.text = csv;
    final states = <bool>[];
    import.addListener(() => states.add(import.isImporting));
    await import.run();
    expect(states, [true, false]);
  });

  test('completeAvatar rellena el avatar que faltaba y respeta el nombre importado', () async {
    picker.text = csv;
    await import.run();
    await subscriptions.completeAvatar(const ChannelInfo(id: 'UCX6OQ3DkcsbYNE6H8uQQuVA', name: 'MrBeast oficial', avatarUrl: 'https://a/b.jpg'));
    final channel = subscriptions.channels.firstWhere((c) => c.id == 'UCX6OQ3DkcsbYNE6H8uQQuVA');
    expect(channel.avatarUrl, 'https://a/b.jpg');
    expect(channel.name, 'MrBeast');
    expect(store.channels['UCX6OQ3DkcsbYNE6H8uQQuVA']!.avatarUrl, 'https://a/b.jpg');
  });

  test('completeAvatar no cambia un avatar que ya había ni resucita un canal anulado', () async {
    await subscriptions.subscribe(const ChannelInfo(id: 'A', name: 'A', avatarUrl: 'https://a/1.jpg'));
    await subscriptions.completeAvatar(const ChannelInfo(id: 'A', name: 'A', avatarUrl: 'https://a/2.jpg'));
    expect(subscriptions.channels.single.avatarUrl, 'https://a/1.jpg');
    await subscriptions.completeAvatar(const ChannelInfo(id: 'Z', name: 'Z', avatarUrl: 'https://a/z.jpg'));
    expect(subscriptions.isSubscribed('Z'), isFalse);
    expect(store.channels.containsKey('Z'), isFalse);
  });
}
