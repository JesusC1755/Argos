import 'package:flutter/services.dart';

import '../domain/ports/file_picker_port.dart';

/// Selector de archivos de Android (`ACTION_OPEN_DOCUMENT`); el contenido lo lee el lado nativo,
/// así que no hace falta ningún permiso de almacenamiento. Ver `MainActivity.kt`.
class NativeFilePicker implements IFilePicker {
  static const MethodChannel _channel = MethodChannel('io.github.jesusc1755/argos/file_picker');

  @override
  Future<String?> pickText() => _channel.invokeMethod<String>('pickText');
}
