import 'package:argos/presentation/controllers/search_history_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SearchHistoryController history;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    history = SearchHistoryController();
    await history.load();
  });

  test('la búsqueda más reciente va primero y no se repite aunque cambien las mayúsculas', () async {
    await history.add('ryan castro');
    await history.add('bad bunny');
    await history.add('Ryan Castro');
    expect(history.entries, ['Ryan Castro', 'bad bunny']);
  });

  test('ignora textos vacíos y guarda como mucho 20', () async {
    await history.add('   ');
    expect(history.entries, isEmpty);
    for (var i = 0; i < 25; i++) {
      await history.add('búsqueda $i');
    }
    expect(history.entries, hasLength(SearchHistoryController.maxEntries));
    expect(history.entries.first, 'búsqueda 24');
  });

  test('se guarda y se recupera, y se puede quitar una o borrar todo', () async {
    await history.add('uno');
    await history.add('dos');
    final reloaded = SearchHistoryController();
    await reloaded.load();
    expect(reloaded.entries, ['dos', 'uno']);

    await reloaded.remove('dos');
    expect(reloaded.entries, ['uno']);
    await reloaded.clear();
    expect(reloaded.entries, isEmpty);
  });
}
