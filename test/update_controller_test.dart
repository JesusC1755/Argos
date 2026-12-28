import 'package:argos/domain/ports/app_updater_port.dart';
import 'package:argos/presentation/controllers/update_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

void main() {
  late FakeAppUpdater updater;
  late UpdateController updates;
  var clock = DateTime(2026, 12, 4, 10);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    clock = DateTime(2026, 12, 4, 10);
    updater = FakeAppUpdater();
    updates = UpdateController(updater: updater, now: () => clock);
  });

  test('con la última versión instalada queda al día y no muestra la barra', () async {
    updater.latest = release('0.1.0');
    await updates.check();
    expect(updates.status, UpdateStatus.upToDate);
    expect(updates.release, isNull);
    expect(updates.latestRelease?.notes, 'Notas');
    expect(updates.showBanner, isFalse);
    expect(updates.installedVersion, '0.1.0');
  });

  test('una versión más nueva queda disponible y muestra la barra', () async {
    updater.latest = release('0.1.1');
    await updates.check();
    expect(updates.status, UpdateStatus.available);
    expect(updates.release?.version.toString(), '0.1.1');
    expect(updates.showBanner, isTrue);
  });

  test('una versión más vieja que la instalada no se ofrece', () async {
    updater.installed = '0.2.0';
    updater.latest = release('0.1.9');
    await updates.check();
    expect(updates.status, UpdateStatus.upToDate);
  });

  test('sin releases queda al día', () async {
    updater.latest = null;
    await updates.check();
    expect(updates.status, UpdateStatus.upToDate);
  });

  test('un release posterior sin APK compatible ofrece sus notas sin permitir la instalación', () async {
    updater.latest = release('0.2.0', compatible: false);
    await updates.check();
    expect(updates.status, UpdateStatus.incompatible);
    expect(updates.latestRelease?.version.toString(), '0.2.0');
    expect(updates.hasUpdate, isFalse);
    expect(updates.showBanner, isFalse);
    await updates.update();
    expect(updater.installs, isEmpty);
  });

  test('al abrir no vuelve a consultar si hace menos de 24 h que estaba al día', () async {
    updater.latest = release('0.1.0');
    await updates.checkOnStartup();
    expect(updater.checks, 1);

    clock = clock.add(const Duration(hours: 23));
    await UpdateController(updater: updater, now: () => clock).checkOnStartup();
    expect(updater.checks, 1);

    clock = clock.add(const Duration(hours: 2));
    await UpdateController(updater: updater, now: () => clock).checkOnStartup();
    expect(updater.checks, 2);
  });

  test('mientras haya una versión nueva sin instalar consulta en cada apertura', () async {
    updater.latest = release('0.1.1');
    await updates.checkOnStartup();
    await UpdateController(updater: updater, now: () => clock).checkOnStartup();
    expect(updater.checks, 2);
  });

  test('al abrir, un fallo de red no muestra error; a mano sí', () async {
    updater.checkFailure = const UpdateException('sin red');
    await updates.checkOnStartup();
    expect(updates.status, UpdateStatus.idle);
    expect(updates.error, isNull);

    await updates.check();
    expect(updates.status, UpdateStatus.error);
    expect(updates.error, contains('sin red'));
    expect(updates.showBanner, isFalse);
  });

  test('"Después" oculta la barra de esa versión, también al reabrir, pero no de una más nueva', () async {
    updater.latest = release('0.1.1');
    await updates.check();
    await updates.dismiss();
    expect(updates.showBanner, isFalse);

    final reopened = UpdateController(updater: updater, now: () => clock);
    await reopened.checkOnStartup();
    expect(reopened.release?.version.toString(), '0.1.1');
    expect(reopened.showBanner, isFalse);

    updater.latest = release('0.1.2');
    await reopened.check();
    expect(reopened.showBanner, isTrue);
  });

  test('actualizar descarga con progreso y abre el instalador', () async {
    updater.latest = release('0.1.1');
    await updates.check();
    final progress = <double?>[];
    updates.addListener(() => progress.add(updates.progress));

    await updates.update();
    expect(updater.installs, [updater.latest]);
    expect(updates.status, UpdateStatus.installing);
    expect(progress, containsAllInOrder([null, 0.5, 1.0]));
  });

  test('si falta el permiso se puede reintentar con el mismo release', () async {
    updater.latest = release('0.1.1');
    updater.installResult = InstallResult.needsPermission;
    await updates.check();
    await updates.update();
    expect(updates.status, UpdateStatus.needsPermission);
    expect(updates.canReopenInstaller, isTrue);
    expect(updates.showBanner, isTrue);

    updater.installResult = InstallResult.started;
    await updates.update();
    expect(updater.installs, [updater.latest, updater.latest]);
    expect(updates.status, UpdateStatus.installing);
  });

  test('un fallo al instalar se muestra y se puede reintentar', () async {
    updater.latest = release('0.1.1');
    updater.installFailure = const UpdateException('firmada con otra clave');
    await updates.check();
    await updates.update();
    expect(updates.status, UpdateStatus.error);
    expect(updates.error, contains('firmada con otra clave'));
    expect(updates.showBanner, isTrue);

    updater.installFailure = null;
    await updates.update();
    expect(updater.installs, hasLength(2));
    expect(updates.status, UpdateStatus.installing);
  });
}
