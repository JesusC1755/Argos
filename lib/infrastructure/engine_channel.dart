import 'package:flutter/services.dart';

/// El canal con el motor nativo (`MainActivity.kt`, `ENGINE_CHANNEL`): búsqueda, canales, datos del
/// video, comentarios, subtítulos, análisis y descargas. Lo comparten todos los motores de Dart.
const MethodChannel engineChannel = MethodChannel('io.github.jesusc1755.argos/engine');
