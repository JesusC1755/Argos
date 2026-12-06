import 'dart:typed_data';

import 'package:argos/domain/models/share_target.dart';
import 'package:argos/presentation/controllers/share_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

ShareTarget _target(String package) => ShareTarget(id: '$package/Send', label: package, icon: Uint8List(0));

void main() {
  late FakeShare engine;
  late ShareController share;

  setUp(() {
    engine = FakeShare();
    share = ShareController(engine: engine);
  });

  test('empieza sin apps hasta la primera lectura', () async {
    engine.available.add(_target('com.whatsapp'));
    expect(share.targets, isEmpty);
    await share.refresh();
    expect(share.targets.map((t) => t.packageName), ['com.whatsapp']);
  });

  test('deja la mensajería y las redes sociales primero', () async {
    engine.available.addAll([_target('com.android.bluetooth'), _target('com.whatsapp')]);
    await share.refresh();
    expect(share.targets.map((t) => t.packageName), ['com.whatsapp', 'com.android.bluetooth']);
  });

  test('una lectura nueva recoge las apps instaladas y quitadas', () async {
    engine.available.add(_target('com.whatsapp'));
    await share.refresh();
    engine.available
      ..clear()
      ..add(_target('org.telegram.messenger'));
    await share.refresh();
    expect(share.targets.map((t) => t.packageName), ['org.telegram.messenger']);
  });

  test('si la lectura falla se conservan las apps de antes', () async {
    engine.available.add(_target('com.whatsapp'));
    await share.refresh();
    engine.failing = true;
    await share.refresh();
    expect(share.targets.map((t) => t.packageName), ['com.whatsapp']);
  });

  test('avisa a quien escucha cuando llegan las apps', () async {
    var notified = 0;
    share.addListener(() => notified++);
    await share.refresh();
    expect(notified, 1);
  });

  test('envía el enlace a la app elegida y al selector del sistema', () async {
    final whatsapp = _target('com.whatsapp');
    await share.shareTo(whatsapp, 'https://youtu.be/abc', subject: 'Un video');
    await share.shareText('https://youtu.be/abc');
    expect(engine.sentTo.single, (targetId: whatsapp.id, text: 'https://youtu.be/abc', subject: 'Un video'));
    expect(engine.chooserTexts, ['https://youtu.be/abc']);
  });
}
