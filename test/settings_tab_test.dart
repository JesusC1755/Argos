import 'dart:convert';
import 'dart:io';

import 'package:argos/core/theme/app_theme.dart';
import 'package:argos/domain/models/download_destination.dart';
import 'package:argos/infrastructure/storage/argos_database.dart';
import 'package:argos/presentation/app_services.dart';
import 'package:argos/presentation/tabs/settings_tab.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  testWidgets('las opciones de Ajustes caben con letra grande y conservan sus acciones', (tester) async {
    const folder = DownloadDestination(
      displayPath: '/storage/emulated/0/Documentos/Cursos/Material/Videos de referencia',
      treeUri: 'content://example/folder',
    );
    SharedPreferences.setMockInitialValues({'download_destination_video': folder.toJson()});
    final messenger = tester.binding.defaultBinaryMessenger;
    for (final channel in ['pip', 'pip_state', 'player_state']) {
      messenger.setMockMethodCallHandler(MethodChannel('io.github.jesusc1755.argos/$channel'), (_) async => null);
    }
    final folderRequests = <MethodCall>[];
    messenger.setMockMethodCallHandler(const MethodChannel('io.github.jesusc1755.argos/folder_picker'), (call) async {
      folderRequests.add(call);
      return switch (call.method) {
        'getDefaultDestination' => '/storage/emulated/0/Download',
        'checkTreeAccess' || 'openFolder' => true,
        _ => null,
      };
    });

    var notificationsGranted = false;
    messenger.setMockMethodCallHandler(const MethodChannel('io.github.jesusc1755.argos/permissions'), (call) async {
      if (call.method == 'request') {
        expect(call.arguments, {'name': 'notifications', 'openSettings': true});
        return notificationsGranted = true;
      }
      return {
        'storage': 'notRequired',
        'notifications': notificationsGranted ? 'granted' : 'denied',
        'battery': 'granted',
      };
    });
    messenger.setMockMethodCallHandler(const MethodChannel('io.github.jesusc1755.argos/updater'), (call) async {
      if (call.method == 'installedVersion') return '0.3.0';
      if (call.method == 'supportedAbis') return ['arm64-v8a'];
      expect(call.method, 'releasePage');
      return jsonEncode([
        {
          'tag_name': 'v0.4.0',
          'draft': false,
          'prerelease': false,
          'body': '## Cambios\n\nMejoras en la **pantalla de ajustes**.\n\n'
              '### Instalación\n\nDescarga el APK.\n\n'
              '## Correcciones\n\nEl reproductor responde al doble toque.',
          'assets': [
            {'name': 'Argos-0.4.0-Android-arm64.apk', 'state': 'uploaded'},
          ],
        },
      ]);
    });

    final services = (await tester.runAsync(() async {
      final directory = await Directory.systemTemp.createTemp('argos-settings-');
      await databaseFactory.setDatabasesPath(directory.path);
      final database = await ArgosDatabase.open();
      addTearDown(() async {
        await database.close();
        await directory.delete(recursive: true);
      });
      final services = await AppServices.create();
      await services.folders.load();
      return services;
    }))!;

    await tester.binding.setSurfaceSize(const Size(320, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.6)),
        child: child!,
      ),
      home: SettingsTab(services: services),
    ));
    await tester.pumpAndSettle();

    expect(find.byTooltip(folder.displayPath), findsOneWidget);
    final path = tester.widget<Text>(find.text(folder.displayPath));
    expect(path.maxLines, 2);
    await tester.tap(find.byTooltip('Abrir carpeta de video'));
    expect(folderRequests.last.method, 'openFolder');
    expect(folderRequests.last.arguments['treeUri'], folder.treeUri);

    expect(find.text('Concedido'), findsOneWidget);
    expect(find.text('Pendiente'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Permitir').hitTestable(), 180);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Permitir'));
    await tester.pumpAndSettle();
    expect(find.text('Concedido'), findsNWidgets(2));

    await tester.scrollUntilVisible(find.text('Solo audio').hitTestable(), 240);
    await tester.pumpAndSettle();
    final backgroundPlayback = find.byType(SegmentedButton<bool>);
    expect(tester.widget<SegmentedButton<bool>>(backgroundPlayback).direction, Axis.vertical);
    await tester.tap(find.text('Solo audio'));
    await tester.pumpAndSettle();
    expect(services.pip.autoEnter, isFalse);

    await tester.scrollUntilVisible(find.text('Buscar actualizaciones').hitTestable(), 240);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Buscar actualizaciones'));
    await tester.pumpAndSettle();
    expect(find.text('Versión instalada 0.3.0'), findsOneWidget);
    expect(find.text('Versión 0.4.0 disponible.'), findsOneWidget);
    await tester.binding.setSurfaceSize(const Size(288, 720));
    await tester.pumpAndSettle();
    final check = find.widgetWithText(TextButton, 'Buscar actualizaciones');
    final install = find.widgetWithText(FilledButton, 'Actualizar');
    expect(check, findsOneWidget);
    expect(install, findsOneWidget);
    expect(tester.getCenter(check).dy, tester.getCenter(install).dy);
    expect(tester.getRect(check).right, lessThan(tester.getRect(install).left));

    await tester.ensureVisible(find.byTooltip('Ver novedades'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ver novedades'));
    await tester.pumpAndSettle();
    expect(find.text('Novedades'), findsOneWidget);
    expect(find.text('Mejoras en la pantalla de ajustes.', findRichText: true), findsOneWidget);
    expect(find.text('El reproductor responde al doble toque.', findRichText: true), findsOneWidget);
    expect(find.text('Descarga el APK.', findRichText: true), findsNothing);
    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
