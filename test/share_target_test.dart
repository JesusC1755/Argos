import 'dart:typed_data';

import 'package:argos/domain/models/share_target.dart';
import 'package:flutter_test/flutter_test.dart';

ShareTarget _target(String package, [String activity = 'Send']) =>
    ShareTarget(id: '$package/$activity', label: package, icon: Uint8List(0));

void main() {
  test('el paquete sale del id del componente', () {
    expect(_target('com.whatsapp', 'com.whatsapp.ContactPicker').packageName, 'com.whatsapp');
  });

  test('la mensajería y las redes sociales van primero, en su orden de prioridad', () {
    final sorted = ShareTarget.prioritized([
      _target('com.android.bluetooth'),
      _target('com.instagram.android'),
      _target('com.google.android.apps.chrome'),
      _target('com.whatsapp'),
      _target('org.telegram.messenger'),
    ]);
    expect(sorted.map((t) => t.packageName), [
      'com.whatsapp',
      'org.telegram.messenger',
      'com.instagram.android',
      'com.android.bluetooth',
      'com.google.android.apps.chrome',
    ]);
  });

  test('el resto conserva el orden del sistema', () {
    final sorted = ShareTarget.prioritized([_target('c.app'), _target('a.app'), _target('b.app')]);
    expect(sorted.map((t) => t.packageName), ['c.app', 'a.app', 'b.app']);
  });

  test('varias actividades de la misma app quedan juntas y en su orden', () {
    final sorted = ShareTarget.prioritized([
      _target('com.facebook.katana', 'Feed'),
      _target('com.android.bluetooth'),
      _target('com.facebook.katana', 'Story'),
    ]);
    expect(sorted.map((t) => t.id), ['com.facebook.katana/Feed', 'com.facebook.katana/Story', 'com.android.bluetooth/Send']);
  });
}
