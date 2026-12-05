import 'package:argos/presentation/widgets/player_panel.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('settlesExpanded', () {
    test('sin velocidad gana el lado más cercano', () {
      expect(settlesExpanded(expansion: 0.7, velocity: 0), isTrue);
      expect(settlesExpanded(expansion: 0.3, velocity: 0), isFalse);
    });

    test('una arrastrada rápida hacia abajo recoge aunque esté casi en grande', () {
      expect(settlesExpanded(expansion: 0.9, velocity: 1200), isFalse);
    });

    test('una arrastrada rápida hacia arriba amplía aunque esté casi recogido', () {
      expect(settlesExpanded(expansion: 0.1, velocity: -1200), isTrue);
    });

    test('una arrastrada lenta no cambia el lado más cercano', () {
      expect(settlesExpanded(expansion: 0.8, velocity: 300), isTrue);
    });
  });
}
