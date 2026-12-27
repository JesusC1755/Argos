import 'dart:async';
import 'dart:io';

import 'package:argos/domain/ports/media_engine_port.dart';
import 'package:argos/infrastructure/engine_channel.dart';
import 'package:argos/infrastructure/native_media_engine.dart';
import 'package:argos/infrastructure/storage/argos_database.dart';
import 'package:argos/main.dart';
import 'package:argos/presentation/app_services.dart';
import 'package:argos/presentation/controllers/home_feed_controller.dart';
import 'package:argos/presentation/tabs/feed_tab.dart';
import 'package:argos/presentation/widgets/compact_nav_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  testWidgets('el canal nativo distingue la verificación de otros errores de análisis', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(engineChannel, (call) async {
      throw PlatformException(code: 'YOUTUBE_VERIFICATION_REQUIRED');
    });

    await expectLater(
      NativeMediaEngine().analyzeUrl('https://www.youtube.com/watch?v=abcdefghijk'),
      throwsA(isA<YouTubeVerificationRequired>()),
    );
  });

  testWidgets('Inicio espera a estar visible y a que termine el análisis de un video', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final messenger = tester.binding.defaultBinaryMessenger;
    for (final name in ['pip_state', 'player_state']) {
      messenger.setMockMethodCallHandler(MethodChannel('io.github.jesusc1755.argos/$name'), (_) async => null);
    }
    final searches = <String>[];
    final analysisReply = Completer<Map<String, Object>>();
    messenger.setMockMethodCallHandler(engineChannel, (call) async {
      if (call.method == 'analyzeUrl') return analysisReply.future;
      expect(call.method, 'search');
      searches.add(call.arguments['query'] as String);
      return '{}';
    });

    final services = (await tester.runAsync(() async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfiNoIsolate;
      final directory = await Directory.systemTemp.createTemp('argos-feed-');
      await databaseFactory.setDatabasesPath(directory.path);
      final database = await ArgosDatabase.open();
      addTearDown(() async {
        await database.close();
        await directory.delete(recursive: true);
      });
      final services = await AppServices.create();
      await services.feedDataReady;
      return services;
    }))!;

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(ArgosApp(services: services));
    // La lectura SQLite se completó fuera del reloj simulado del widget.
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    expect(searches, isEmpty);

    await tester.tap(find.byIcon(Icons.history_rounded));
    await tester.pump();
    expect(tester.widget<CompactNavBar>(find.byType(CompactNavBar)).selectedIndex, 2);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump(const Duration(seconds: 3));
    expect(searches, isEmpty);

    await tester.tap(find.text('Inicio'));
    await tester.pump();
    expect(tester.widget<CompactNavBar>(find.byType(CompactNavBar)).selectedIndex, 0);
    expect(tester.binding.lifecycleState, AppLifecycleState.resumed);
    expect(Navigator.of(tester.element(find.byType(FeedTab))).canPop(), isFalse);
    final analysis = services.downloads.analyze('https://www.youtube.com/watch?v=abcdefghijk');
    await tester.pump(const Duration(seconds: 3));
    expect(searches, isEmpty);

    analysisReply.complete({'json': '{}', 'fromCache': true});
    expect((await analysis)?.fromCache, isTrue);
    expect(services.downloads.isAnalyzing, isFalse);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(searches, HomeFeedController.seedQueries);

    searches.clear();
    final homeRefresh = tester.widget<RefreshIndicator>(
      find.descendant(of: find.byType(FeedTab), matching: find.byType(RefreshIndicator)),
    );
    await homeRefresh.onRefresh();
    expect(searches, HomeFeedController.seedQueries);
  });
}
