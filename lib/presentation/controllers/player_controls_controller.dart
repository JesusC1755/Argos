import 'dart:async';

import 'package:flutter/foundation.dart';

import 'player_controller.dart';

/// Si los controles sobre el video se ven. Se ocultan solos unos segundos después de la última
/// vez que se mostraron, pero solo mientras el video reproduce: en pausa se quedan a la vista.
class PlayerControlsController extends ChangeNotifier {
  final PlayerController _player;
  final Duration _autoHide;

  PlayerControlsController({required PlayerController player, Duration autoHide = const Duration(seconds: 3)})
      : _player = player,
        _autoHide = autoHide,
        _playing = player.state.isPlaying {
    _player.addListener(_onPlayerChanged);
  }

  bool _visible = true;
  bool _playing;
  Timer? _timer;

  bool get isVisible => _visible;

  /// Muestra los controles y reinicia la cuenta atrás para ocultarlos.
  void show() {
    _restartTimer();
    if (_visible) return;
    _visible = true;
    notifyListeners();
  }

  void hide() {
    _timer?.cancel();
    if (!_visible) return;
    _visible = false;
    notifyListeners();
  }

  void toggle() => _visible ? hide() : show();

  void _onPlayerChanged() {
    final playing = _player.state.isPlaying;
    if (playing == _playing) return;
    _playing = playing;
    show();
  }

  void _restartTimer() {
    _timer?.cancel();
    _timer = _playing ? Timer(_autoHide, hide) : null;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _player.removeListener(_onPlayerChanged);
    super.dispose();
  }
}
