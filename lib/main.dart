import 'dart:async';

import 'package:flutter/material.dart';

import 'core/logging/app_logger.dart';
import 'core/theme/app_theme.dart';
import 'presentation/app_services.dart';
import 'presentation/screens/argos_shell.dart';

void main() {
  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();
    FlutterError.onError = (details) => talker.handle(details.exception, details.stack);
    final services = await AppServices.create();
    runApp(ArgosApp(services: services));
    unawaited(services.load());
  }, (error, stack) {
    talker.handle(error, stack);
  });
}

class ArgosApp extends StatelessWidget {
  final AppServices services;

  const ArgosApp({super.key, required this.services});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Argos',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      home: ArgosShell(services: services),
    );
  }
}
