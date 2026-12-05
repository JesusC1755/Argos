import 'package:argos/presentation/controllers/pip_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

void main() {
  late FakePictureInPicture engine;
  late PipController pip;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    engine = FakePictureInPicture();
    pip = PipController(engine: engine);
  });

  test('por defecto prefiere la ventana flotante, pero solo se activa con el video a la vista', () async {
    await pip.load();
    expect(pip.autoEnter, isTrue);
    expect(engine.autoEnterCalls.last, isFalse);

    await pip.setVideoOnScreen(true);
    expect(engine.autoEnterCalls.last, isTrue);

    await pip.setVideoOnScreen(false);
    expect(engine.autoEnterCalls.last, isFalse);
  });

  test('con la preferencia en "solo audio" nunca se activa sola', () async {
    await pip.setAutoEnter(false);
    await pip.setVideoOnScreen(true);
    expect(engine.autoEnterCalls.last, isFalse);
  });

  test('la preferencia se recuerda', () async {
    await pip.setAutoEnter(false);
    final reloaded = PipController(engine: FakePictureInPicture());
    await reloaded.load();
    expect(reloaded.autoEnter, isFalse);
  });

  test('inPip sigue los avisos del sistema', () {
    expect(pip.inPip, isFalse);
    engine.controller.add(true);
    expect(pip.inPip, isTrue);
    engine.controller.add(false);
    expect(pip.inPip, isFalse);
  });

  test('enter entrega el resultado del sistema', () async {
    expect(await pip.enter(), isTrue);
    engine.canEnter = false;
    expect(await pip.enter(), isFalse);
  });
}
