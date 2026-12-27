import 'dart:io';

import 'package:argos/infrastructure/engine_channel.dart';
import 'package:argos/infrastructure/storage/argos_database.dart';
import 'package:argos/presentation/app_services.dart';
import 'package:argos/presentation/widgets/watch_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fakes.dart';

void main() {
  testWidgets('puede compartir y ofrecer la suscripción local sin datos de YouTube', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final messenger = tester.binding.defaultBinaryMessenger;
    final requests = <String>[];
    final copied = <String>[];
    messenger.setMockMethodCallHandler(engineChannel, (call) async {
      requests.add(call.method);
      return null;
    });
    messenger.setMockMethodCallHandler(const MethodChannel('io.github.jesusc1755.argos/share'), (_) async => []);
    for (final name in ['pip_state', 'player_state']) {
      messenger.setMockMethodCallHandler(MethodChannel('io.github.jesusc1755.argos/$name'), (_) async => null);
    }
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied.add(call.arguments['text'] as String);
      return null;
    });

    final services = (await tester.runAsync(() async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfiNoIsolate;
      final directory = await Directory.systemTemp.createTemp('argos-watch-page-');
      await databaseFactory.setDatabasesPath(directory.path);
      final database = await ArgosDatabase.open();
      addTearDown(() async {
        await database.close();
        await directory.delete(recursive: true);
      });
      return AppServices.create();
    }))!;

    final current = video('aaaaaaaaaaa', channelId: 'UC1');
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: WatchPage(services: services, video: current, onOpenChannel: (_) {})),
    ));
    final subscribe = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Suscribirse'));
    expect(subscribe.onPressed, isNotNull);

    await tester.tap(find.byTooltip('Compartir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copiar enlace'));
    await tester.pumpAndSettle();
    expect(copied, [current.shareUrl]);
    expect(requests, isEmpty);
  });
}
