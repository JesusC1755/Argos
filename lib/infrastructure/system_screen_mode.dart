import 'package:flutter/services.dart';

import '../domain/ports/screen_mode_port.dart';

/// Orientación y barras del sistema. La app va siempre en vertical: solo la pantalla completa
/// del video gira a horizontal, con las dos orientaciones para que mande el sensor.
class SystemScreenMode implements IScreenMode {
  @override
  Future<void> setFullscreen(bool fullscreen) async {
    await SystemChrome.setPreferredOrientations(
      fullscreen ? [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight] : [DeviceOrientation.portraitUp],
    );
    await SystemChrome.setEnabledSystemUIMode(fullscreen ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge);
  }
}
