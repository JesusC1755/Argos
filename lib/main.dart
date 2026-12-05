import 'dart:async';

import 'package:flutter/material.dart';

import 'core/logging/app_logger.dart';
import 'infrastructure/native_media_engine.dart';
import 'infrastructure/native_player_engine.dart';
import 'presentation/controllers/download_controller.dart';
import 'presentation/controllers/download_folders_controller.dart';
import 'presentation/controllers/player_controller.dart';
import 'presentation/screens/download_playground_screen.dart';

void main() {
  runZonedGuarded(() {
    WidgetsFlutterBinding.ensureInitialized();
    FlutterError.onError = (details) => talker.handle(details.exception, details.stack);
    runApp(const ArgosApp());
  }, (error, stack) {
    talker.handle(error, stack);
  });
}

class ArgosApp extends StatelessWidget {
  const ArgosApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Argos',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.red, brightness: Brightness.dark, useMaterial3: true),
      home: const _DownloadPlayground(),
    );
  }
}

/// Crea los controladores de descarga y reproducción de la pantalla provisional.
class _DownloadPlayground extends StatefulWidget {
  const _DownloadPlayground();

  @override
  State<_DownloadPlayground> createState() => _DownloadPlaygroundState();
}

class _DownloadPlaygroundState extends State<_DownloadPlayground> {
  late final DownloadFoldersController _folders = DownloadFoldersController()..load();
  late final DownloadController _downloads = DownloadController(engine: NativeMediaEngine(), folders: _folders)
    ..restoreActiveDownload();
  late final PlayerController _player = PlayerController(engine: NativePlayerEngine());

  @override
  void dispose() {
    _player.dispose();
    _downloads.dispose();
    _folders.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DownloadPlaygroundScreen(downloads: _downloads, player: _player);
}
