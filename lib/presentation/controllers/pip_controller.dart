import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/ports/picture_in_picture_port.dart';

/// Ventana flotante: la preferencia de entrar en ella al salir de la app y su estado actual.
class PipController extends ChangeNotifier {
  static const String _key = 'pip_on_leave';

  final IPictureInPicture _engine;
  late final StreamSubscription<bool> _subscription;

  PipController({required IPictureInPicture engine}) : _engine = engine {
    _subscription = _engine.changes.listen((inPip) {
      _inPip = inPip;
      notifyListeners();
    });
  }

  bool _autoEnter = true;
  bool _videoOnScreen = false;
  bool _inPip = false;

  /// Preferencia: al salir de la app con un video, ventana flotante (true) o solo audio (false).
  bool get autoEnter => _autoEnter;

  /// La app está dentro de la ventana flotante.
  bool get inPip => _inPip;

  Future<void> load() async {
    _autoEnter = (await SharedPreferences.getInstance()).getBool(_key) ?? true;
    notifyListeners();
    await _sync();
  }

  Future<void> setAutoEnter(bool enabled) async {
    _autoEnter = enabled;
    notifyListeners();
    await (await SharedPreferences.getInstance()).setBool(_key, enabled);
    await _sync();
  }

  /// La pantalla del video está a la vista (o dejó de estarlo): solo entonces tiene sentido
  /// entrar sola en ventana flotante, porque esa ventana muestra lo que haya en pantalla.
  Future<void> setVideoOnScreen(bool onScreen) {
    _videoOnScreen = onScreen;
    return _sync();
  }

  Future<bool> enter() => _engine.enter();

  Future<void> _sync() => _engine.setAutoEnter(_autoEnter && _videoOnScreen);

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
