import 'package:argos/core/utils/relative_time.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('convierte las unidades de YouTube en español', () {
    expect(RelativeTime.age('hace 30 segundos'), const Duration(seconds: 30));
    expect(RelativeTime.age('hace 5 minutos'), const Duration(minutes: 5));
    expect(RelativeTime.age('hace 1 hora'), const Duration(hours: 1));
    expect(RelativeTime.age('hace 3 días'), const Duration(days: 3));
    expect(RelativeTime.age('hace 2 semanas'), const Duration(days: 14));
    expect(RelativeTime.age('hace 1 mes'), const Duration(days: 30));
    expect(RelativeTime.age('hace 4 meses'), const Duration(days: 120));
    expect(RelativeTime.age('hace 2 años'), const Duration(days: 730));
  });

  test('acepta prefijos como "Estrenado" y devuelve null si no hay fecha', () {
    expect(RelativeTime.age('Estrenado hace 2 días'), const Duration(days: 2));
    expect(RelativeTime.age('15 dic 2025'), isNull);
    expect(RelativeTime.age(null), isNull);
  });

  test('las unidades mayores son más antiguas', () {
    expect(RelativeTime.age('hace 1 semana')! > RelativeTime.age('hace 6 días')!, isTrue);
  });
}
