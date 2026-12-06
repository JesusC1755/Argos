import 'package:argos/domain/models/player_state.dart';
import 'package:argos/presentation/controllers/player_controller.dart';
import 'package:argos/presentation/controllers/player_controls_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

void main() {
  late FakePlayerEngine engine;
  late PlayerController player;
  late PlayerControlsController controls;

  setUp(() {
    engine = FakePlayerEngine();
    player = PlayerController(engine: engine);
    controls = PlayerControlsController(player: player, autoHide: const Duration(milliseconds: 30));
  });

  tearDown(() => controls.dispose());

  Future<void> pause() => Future<void>.delayed(const Duration(milliseconds: 80));

  test('empieza visible y, en pausa, no se oculta solo', () async {
    expect(controls.isVisible, isTrue);
    await pause();
    expect(controls.isVisible, isTrue);
  });

  test('al reproducir se ocultan solos tras unos segundos', () async {
    engine.controller.add(const PlayerState(isPlaying: true));
    expect(controls.isVisible, isTrue);
    await pause();
    expect(controls.isVisible, isFalse);
  });

  test('mostrarlos reinicia la cuenta atrás', () async {
    engine.controller.add(const PlayerState(isPlaying: true));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    controls.show();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(controls.isVisible, isTrue);
    await pause();
    expect(controls.isVisible, isFalse);
  });

  test('un toque los alterna', () {
    controls.toggle();
    expect(controls.isVisible, isFalse);
    controls.toggle();
    expect(controls.isVisible, isTrue);
  });

  test('al pausar vuelven a verse y se quedan', () async {
    engine.controller.add(const PlayerState(isPlaying: true));
    await pause();
    expect(controls.isVisible, isFalse);

    engine.controller.add(const PlayerState(isPlaying: false));
    expect(controls.isVisible, isTrue);
    await pause();
    expect(controls.isVisible, isTrue);
  });

  test('avisa solo cuando cambia la visibilidad', () {
    var notified = 0;
    controls.addListener(() => notified++);
    controls.show();
    controls.hide();
    controls.hide();
    expect(notified, 1);
  });
}
