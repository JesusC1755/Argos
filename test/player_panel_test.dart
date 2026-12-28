import 'dart:io';

import 'package:argos/domain/models/video_summary.dart';
import 'package:argos/infrastructure/engine_channel.dart';
import 'package:argos/infrastructure/storage/argos_database.dart';
import 'package:argos/presentation/app_services.dart';
import 'package:argos/presentation/widgets/player_controls_overlay.dart';
import 'package:argos/presentation/widgets/player_panel.dart';
import 'package:argos/presentation/widgets/video_surface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  group('settlesExpanded', () {
    test('sin velocidad gana el lado más cercano', () {
      expect(settlesExpanded(expansion: 0.7, velocity: 0), isTrue);
      expect(settlesExpanded(expansion: 0.3, velocity: 0), isFalse);
    });

    test('una arrastrada rápida hacia abajo recoge aunque esté casi en grande', () {
      expect(settlesExpanded(expansion: 0.9, velocity: 1200), isFalse);
    });

    test('una arrastrada rápida hacia arriba amplía aunque esté casi recogido', () {
      expect(settlesExpanded(expansion: 0.1, velocity: -1200), isTrue);
    });

    test('una arrastrada lenta no cambia el lado más cercano', () {
      expect(settlesExpanded(expansion: 0.8, velocity: 300), isTrue);
    });
  });

  testWidgets('el doble toque salta según el lado y respeta los límites del video', (tester) async {
    const playerState = 'io.github.jesusc1755.argos/player_state';
    const duration = 120000;
    const video = VideoSummary(
      id: 'aaaaaaaaaaa',
      title: 'Un video',
      channel: 'Canal',
      duration: Duration(minutes: 2),
    );
    SharedPreferences.setMockInitialValues({});
    final messenger = tester.binding.defaultBinaryMessenger;
    final seeks = <int>[];
    messenger.setMockMethodCallHandler(const MethodChannel('io.github.jesusc1755.argos/pip_state'), (_) async => null);
    messenger.setMockMethodCallHandler(const MethodChannel(playerState), (_) async => null);
    messenger.setMockMethodCallHandler(const MethodChannel('io.github.jesusc1755.argos/player'), (call) async {
      if (call.method == 'seekTo') seeks.add(call.arguments['positionMs'] as int);
      return null;
    });
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, (call) async {
      if (call.method == 'create') return 1;
      if (call.method == 'resize') return {'width': call.arguments['width'], 'height': call.arguments['height']};
      return null;
    });
    messenger.setMockMethodCallHandler(engineChannel, (call) async => switch (call.method) {
          'analyzeUrl' => {'json': '{"formats":[{"width":1280,"height":720,"vcodec":"avc1"}]}'},
          'watchNext' => '{"videoOwnerRenderer":{"navigationEndpoint":{"browseEndpoint":{"browseId":"UC1"}},'
              '"title":{"simpleText":"Canal"}}}',
          _ => null,
        });

    final services = (await tester.runAsync(() async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfiNoIsolate;
      final directory = await Directory.systemTemp.createTemp('argos-player-panel-');
      await databaseFactory.setDatabasesPath(directory.path);
      final database = await ArgosDatabase.open();
      addTearDown(() async {
        await database.close();
        await directory.delete(recursive: true);
      });
      final services = await AppServices.create();
      await services.nowPlaying.open(video);
      services.nowPlaying.setExpanded(true);
      await services.videoDetails.loadDetails();
      return services;
    }))!;
    final expansion = AnimationController(vsync: tester, value: 1);
    addTearDown(expansion.dispose);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: PlayerPanel(
          services: services,
          expansion: expansion,
          systemInsets: EdgeInsets.zero,
          onOpenChannel: (_) {},
        ),
      ),
    ));

    Future<void> showPosition(int position) async {
      await tester.runAsync(() async {
        tester.binding.channelBuffers.push(
          playerState,
          const StandardMethodCodec().encodeSuccessEnvelope({'position': position, 'duration': duration}),
          (_) {},
        );
        await Future<void>.delayed(Duration.zero);
      });
      await tester.pump();
      expect(services.player.state.position, Duration(milliseconds: position));
      expect(services.player.canSeek, isTrue);
    }

    Offset onSide({required bool right}) {
      final surface = tester.getRect(find.byType(VideoSurface));
      return Offset(surface.left + surface.width * (right ? 0.9 : 0.1), surface.center.dy);
    }

    Future<void> doubleTap({required bool right}) async {
      final point = onSide(right: right);
      await tester.tapAt(point);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(point);
      await tester.pump();
    }

    final controls = find.descendant(of: find.byType(PlayerControlsOverlay), matching: find.byType(AnimatedOpacity));
    await showPosition(40000);
    await doubleTap(right: true);
    expect(seeks, [50000]);
    expect(find.text('+10 s'), findsOneWidget);
    expect(tester.widget<AnimatedOpacity>(controls).opacity, 1);

    await showPosition(50000);
    await doubleTap(right: false);
    expect(seeks, [50000, 40000]);
    expect(find.text('−10 s'), findsOneWidget);

    await tester.tapAt(onSide(right: true));
    await tester.pump(const Duration(milliseconds: 350));
    expect(tester.widget<AnimatedOpacity>(controls).opacity, 0);
    expect(seeks, hasLength(2));

    services.fullscreen.enter();
    await showPosition(116000);
    await doubleTap(right: true);
    expect(seeks.last, duration);

    await showPosition(4000);
    await doubleTap(right: false);
    expect(seeks.last, 0);
    expect(seeks, hasLength(4));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('−10 s'), findsNothing);

    services.fullscreen.exit();
    await tester.pump();
    await tester.flingFrom(onSide(right: true), const Offset(0, 200), 1500);
    await tester.pumpAndSettle();
    expect(expansion.value, 0);

    await tester.tapAt(onSide(right: true));
    await tester.pumpAndSettle();
    expect(expansion.value, 1);
    expect(seeks, hasLength(4));
  });
}
