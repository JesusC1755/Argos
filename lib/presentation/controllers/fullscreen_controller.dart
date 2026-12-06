import 'package:flutter/foundation.dart';

import '../../domain/ports/screen_mode_port.dart';
import 'now_playing_controller.dart';

/// Pantalla completa del video: horizontal y sin barras del sistema. Solo se puede entrar con el
/// video en grande, y se sale sola al recogerlo a la tarjeta o cerrarlo.
class FullscreenController extends ChangeNotifier {
  final IScreenMode _screenMode;
  final NowPlayingController _nowPlaying;

  FullscreenController({required IScreenMode screenMode, required NowPlayingController nowPlaying})
      : _screenMode = screenMode,
        _nowPlaying = nowPlaying {
    _nowPlaying.addListener(_onNowPlayingChanged);
  }

  bool _fullscreen = false;

  bool get isFullscreen => _fullscreen;

  /// Deja la app en vertical y con las barras: es como debe arrancar.
  Future<void> reset() => _screenMode.setFullscreen(false);

  void enter() {
    if (_fullscreen || !_nowPlaying.isExpanded) return;
    _set(true);
  }

  void exit() {
    if (!_fullscreen) return;
    _set(false);
  }

  void toggle() => _fullscreen ? exit() : enter();

  void _set(bool fullscreen) {
    _fullscreen = fullscreen;
    notifyListeners();
    _screenMode.setFullscreen(fullscreen);
  }

  void _onNowPlayingChanged() {
    if (_fullscreen && !_nowPlaying.isExpanded) exit();
  }

  @override
  void dispose() {
    _nowPlaying.removeListener(_onNowPlayingChanged);
    super.dispose();
  }
}
