import 'dart:async';
import 'dart:io';

import 'package:argos/domain/models/search_page.dart';
import 'package:argos/domain/models/video_summary.dart';
import 'package:argos/infrastructure/storage/argos_database.dart';
import 'package:argos/presentation/app_services.dart';
import 'package:argos/presentation/controllers/paged_videos_controller.dart';
import 'package:argos/presentation/widgets/feed_video_list.dart';
import 'package:argos/presentation/widgets/paged_video_list.dart';
import 'package:argos/presentation/widgets/video_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _video = VideoSummary(id: 'video', title: 'Un video', channel: 'Canal', duration: Duration(minutes: 2));

class _Pages extends PagedVideosController {
  final nextPage = Completer<SearchPage>();

  Future<void> show(Future<SearchPage> page) =>
      loadFirst(() => page, failure: 'No se pudieron cargar los videos');

  @override
  Future<SearchPage> fetchMore(String token) => nextPage.future;
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  Future<AppServices> createServices(WidgetTester tester) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    for (final channel in ['pip_state', 'player_state']) {
      messenger.setMockMethodCallHandler(MethodChannel('io.github.jesusc1755.argos/$channel'), (_) async => null);
    }
    return (await tester.runAsync(() async {
      final directory = await Directory.systemTemp.createTemp('argos-video-lists-');
      await databaseFactory.setDatabasesPath(directory.path);
      final database = await ArgosDatabase.open();
      addTearDown(() async {
        await database.close();
        await directory.delete(recursive: true);
      });
      return AppServices.create();
    }))!;
  }

  testWidgets('Inicio conserva los videos de la caché durante una actualización', (tester) async {
    final services = await createServices(tester);
    Future<void> show(List<VideoSummary> videos, {required bool loading}) => tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: FeedVideoList(
              services: services,
              videos: videos,
              isLoading: loading,
              emptyText: 'Sin videos',
              insetVideoTiles: true,
            ),
          ),
        ));

    await show(const [_video], loading: true);
    expect(find.byType(VideoTile), findsOneWidget);
    expect(find.byType(VideoListSkeleton), findsNothing);

    await show(const [], loading: true);
    expect(find.byType(VideoListSkeleton), findsOneWidget);
    expect(find.text('Sin videos'), findsNothing);

    await show(const [], loading: false);
    expect(find.byType(VideoListSkeleton), findsNothing);
    expect(find.text('Sin videos'), findsOneWidget);
  });

  testWidgets('la primera página ocupa la lista y las siguientes cargan al pie', (tester) async {
    final services = await createServices(tester);
    final pages = _Pages();
    addTearDown(pages.dispose);
    final firstPage = Completer<SearchPage>();
    final firstLoad = pages.show(firstPage.future);
    final skeleton = find.byType(VideoListSkeleton);

    await tester.binding.setSurfaceSize(const Size(400, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: PagedVideoList(
          services: services,
          controller: pages,
          header: const Text('Encabezado'),
          emptyText: 'Sin resultados',
          onRetry: () {},
          insetVideoTiles: true,
        ),
      ),
    ));
    expect(find.text('Encabezado'), findsOneWidget);
    expect(tester.widget<VideoListSkeleton>(skeleton).count, 3);
    expect(find.text('Sin resultados'), findsNothing);

    firstPage.complete(const SearchPage(items: [_video], nextToken: 'siguiente'));
    await firstLoad;
    await tester.pump();
    expect(find.byType(VideoTile), findsOneWidget);
    expect(skeleton, findsNothing);

    final nextLoad = pages.loadMore();
    await tester.pump();
    expect(tester.widget<VideoListSkeleton>(skeleton).count, 1);
    expect(tester.getTopLeft(skeleton).dy, greaterThanOrEqualTo(tester.getBottomLeft(find.byType(VideoTile)).dy));

    pages.nextPage.completeError(StateError('Sin conexión'));
    await nextLoad;
    await tester.pump();
    expect(skeleton, findsNothing);
    expect(find.byType(VideoTile), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);

    await pages.show(Future.value(const SearchPage(items: [])));
    await tester.pump();
    expect(skeleton, findsNothing);
    expect(find.text('Sin resultados'), findsOneWidget);
  });
}
