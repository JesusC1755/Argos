import 'dart:async';

import 'package:argos/domain/models/player_state.dart';
import 'package:argos/presentation/controllers/player_controller.dart';
import 'package:argos/presentation/controllers/player_controls_controller.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

const _hideAfter = Duration(seconds: 3);

void _withControls(void Function(FakeAsync, FakePlayerEngine, PlayerControlsController) check) {
  fakeAsync((clock) {
    final engine = FakePlayerEngine();
    final player = PlayerController(engine: engine);
    final controls = PlayerControlsController(player: player, autoHide: _hideAfter);
    try {
      check(clock, engine, controls);
    } finally {
      controls.dispose();
      player.dispose();
      unawaited(engine.controller.close());
      clock.flushMicrotasks();
    }
  });
}

void main() {
  test('empiezan visibles y, en pausa, siguen a la vista', () {
    _withControls((clock, _, controls) {
      expect(controls.isVisible, isTrue);
      clock.elapse(_hideAfter);
      expect(controls.isVisible, isTrue);
    });
  });

  test('se ocultan durante la reproducción y vuelven a verse al pausar', () {
    _withControls((clock, engine, controls) {
      engine.controller.add(const PlayerState(isPlaying: true));
      expect(controls.isVisible, isTrue);
      clock.elapse(_hideAfter);
      expect(controls.isVisible, isFalse);

      engine.controller.add(const PlayerState(isPlaying: false));
      expect(controls.isVisible, isTrue);
      clock.elapse(_hideAfter);
      expect(controls.isVisible, isTrue);
    });
  });

  test('mostrarlos reinicia la cuenta atrás', () {
    _withControls((clock, engine, controls) {
      engine.controller.add(const PlayerState(isPlaying: true));
      clock.elapse(const Duration(seconds: 2));
      controls.show();
      clock.elapse(const Duration(seconds: 2));
      expect(controls.isVisible, isTrue);
      clock.elapse(const Duration(seconds: 1));
      expect(controls.isVisible, isFalse);
    });
  });

  test('un toque los alterna', () {
    _withControls((_, __, controls) {
      controls.toggle();
      expect(controls.isVisible, isFalse);
      controls.toggle();
      expect(controls.isVisible, isTrue);
    });
  });

  test('avisa solo cuando cambia la visibilidad', () {
    _withControls((_, __, controls) {
      var notified = 0;
      controls.addListener(() => notified++);
      controls.show();
      controls.hide();
      controls.hide();
      expect(notified, 1);
    });
  });
}
