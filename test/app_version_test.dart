import 'package:argos/core/utils/app_version.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('lee X.Y.Z con o sin v inicial y con sufijos', () {
    expect(AppVersion.parse('v0.2.0'), const AppVersion(0, 2, 0));
    expect(AppVersion.parse('1.12.3'), const AppVersion(1, 12, 3));
    expect(AppVersion.parse('0.1.0+4'), const AppVersion(0, 1, 0));
    expect(AppVersion.parse('v2.0.0-beta'), const AppVersion(2, 0, 0));
  });

  test('los textos que no son una versión dan null', () {
    expect(AppVersion.parse(null), isNull);
    expect(AppVersion.parse(''), isNull);
    expect(AppVersion.parse('latest'), isNull);
    expect(AppVersion.parse('1.2'), isNull);
  });

  test('compara número a número, no como texto', () {
    expect(AppVersion.parse('0.10.0')! > AppVersion.parse('0.9.0')!, isTrue);
    expect(AppVersion.parse('1.0.0')! > AppVersion.parse('0.99.99')!, isTrue);
    expect(AppVersion.parse('0.1.1')! > AppVersion.parse('0.1.0')!, isTrue);
    expect(AppVersion.parse('0.1.0')! > AppVersion.parse('v0.1.0')!, isFalse);
    expect(AppVersion.parse('0.1.0'), AppVersion.parse('v0.1.0'));
  });

  test('toString da X.Y.Z', () {
    expect(AppVersion.parse('v0.2.0').toString(), '0.2.0');
  });
}
