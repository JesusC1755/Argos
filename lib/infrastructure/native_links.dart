import 'package:flutter/services.dart';

import '../domain/ports/links_port.dart';

/// Abre enlaces fuera de la app: lo hace `MainActivity.kt`.
class NativeLinks implements ILinks {
  static const MethodChannel _channel = MethodChannel('io.github.jesusc1755.argos/links');

  @override
  Future<bool> open(String url) async => await _channel.invokeMethod<bool>('open', {'url': url}) ?? false;
}
