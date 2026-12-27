import 'dart:io';

import 'package:argos/domain/models/video_summary.dart';
import 'package:argos/infrastructure/storage/argos_database.dart';
import 'package:argos/presentation/app_services.dart';
import 'package:argos/presentation/tabs/history_tab.dart';
import 'package:argos/presentation/widgets/video_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _guide = VideoSummary(
  id: 'a',
  title: 'Guía de exploración',
  channel: 'Arcadia',
  duration: Duration(minutes: 10),
);
const _game = VideoSummary(
  id: 'b',
  title: 'Viaje al norte',
  channel: 'Arcadia',
  duration: Duration(minutes: 15),
);

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  Future<(AppServices, Database)> openHistory(WidgetTester tester, {bool seed = true}) async {
    SharedPreferences.setMockInitialValues({});
    final messenger = tester.binding.defaultBinaryMessenger;
    for (final channel in ['pip_state', 'player_state']) {
      messenger.setMockMethodCallHandler(MethodChannel('io.github.jesusc1755.argos/$channel'), (_) async => null);
    }
    final result = (await tester.runAsync(() async {
      final directory = await Directory.systemTemp.createTemp('argos-history-tab-');
      await databaseFactory.setDatabasesPath(directory.path);
      final database = await ArgosDatabase.open();
      addTearDown(() async {
        await database.close();
        await directory.delete(recursive: true);
      });
      final services = await AppServices.create();
      if (seed) {
        await services.watchHistory.load();
        await services.watchHistory.savePosition(_guide, const Duration(minutes: 3));
        await services.watchHistory.record(_game);
      }
      return (services, database);
    }))!;

    await tester.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: HistoryTab(services: result.$1)));
    return result;
  }

  testWidgets('muestra tarjetas de carga hasta que termina la lectura del historial', (tester) async {
    final (services, _) = await openHistory(tester, seed: false);
    expect(find.byType(VideoListSkeleton), findsOneWidget);
    expect(find.text('Aún no has visto videos'), findsNothing);

    await tester.runAsync(services.watchHistory.load);
    await tester.pump();
    expect(find.byType(VideoListSkeleton), findsNothing);
    expect(find.text('Aún no has visto videos'), findsOneWidget);
  });

  testWidgets('filtra por título o canal, conserva el orden y permite limpiar la búsqueda', (tester) async {
    await openHistory(tester);
    final field = find.byType(TextField);
    expect(find.text('Buscar en el historial'), findsOneWidget);

    await tester.enterText(field, '  GUÍA ');
    await tester.pump();
    final tile = tester.widget<VideoTile>(find.byType(VideoTile));
    expect(tile.video.id, 'a');
    expect(tile.progress, closeTo(0.3, 0.01));

    await tester.enterText(field, 'arcadia');
    await tester.pump();
    expect(tester.getTopLeft(find.text(_game.title)).dy, lessThan(tester.getTopLeft(find.text(_guide.title)).dy));

    await tester.enterText(field, 'sin coincidencias');
    await tester.pump();
    expect(find.text('No se encontraron videos en el historial.'), findsOneWidget);
    expect(find.byType(VideoTile), findsNothing);

    await tester.tap(find.byTooltip('Borrar'));
    await tester.pump();
    expect(find.byType(VideoTile), findsNWidgets(2));
  });

  testWidgets('cancelar conserva todo y confirmar borra también los videos ocultos por el filtro', (tester) async {
    final (services, database) = await openHistory(tester);
    await tester.enterText(find.byType(TextField), 'guía');
    await tester.pump();
    expect(find.byType(VideoTile), findsOneWidget);

    await tester.tap(find.text('Borrar todo'));
    await tester.pumpAndSettle();
    expect(find.text('¿Seguro que deseas borrar todo el historial?'), findsOneWidget);
    expect(services.watchHistory.entries, hasLength(2));
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(services.watchHistory.entries, hasLength(2));
    expect(find.byType(VideoTile), findsOneWidget);

    await tester.tap(find.text('Borrar todo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Borrar historial'));
    await tester.pumpAndSettle();
    expect(services.watchHistory.entries, isEmpty);
    expect(find.text('Aún no has visto videos'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
    expect(await tester.runAsync(() => database.query('watch_history')), isEmpty);
  });
}
