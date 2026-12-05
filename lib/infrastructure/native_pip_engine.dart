import 'package:flutter/services.dart';

import '../domain/ports/picture_in_picture_port.dart';

/// Ventana flotante de Android: la gestiona `MainActivity.kt`.
class NativePipEngine implements IPictureInPicture {
  static const MethodChannel _channel = MethodChannel('io.github.jesusc1755.argos/pip');
  static const EventChannel _stateChannel = EventChannel('io.github.jesusc1755.argos/pip_state');

  @override
  Stream<bool> get changes => _stateChannel.receiveBroadcastStream().map((event) => event == true);

  @override
  Future<void> setAutoEnter(bool enabled) => _channel.invokeMethod('setAutoEnter', {'enabled': enabled});

  @override
  Future<bool> enter() async => await _channel.invokeMethod<bool>('enter') ?? false;
}
