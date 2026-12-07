import 'package:flutter_test/flutter_test.dart';

import '../../tool/src/update_decision.dart';
import '../../tool/src/verdict.dart';

CheckResult _r(String id, Verdict verdict) => CheckResult(id, verdict, '');

List<CheckResult> _all(Verdict verdict, [Map<String, Verdict> overrides = const {}]) =>
    [for (final id in ['analysis', 'search', 'watch']) _r(id, overrides[id] ?? verdict)];

void main() {
  test('con todo en orden no se cambia nada, aunque yt-dlp vaya por delante', () {
    final d = UpdateDecision.decide(before: _all(Verdict.ok), after: _all(Verdict.ok));
    expect(d.action, UpdateAction.notNeeded);
  });

  test('si las versiones propuestas arreglan lo rechazado, se aplican', () {
    final d = UpdateDecision.decide(
      before: _all(Verdict.ok, {'search': Verdict.clientRejected}),
      after: _all(Verdict.ok),
    );
    expect(d.action, UpdateAction.apply);
    expect(d.reason, contains('search'));
  });

  test('si siguen rechazadas, no se arregla con versiones', () {
    final bad = _all(Verdict.ok, {'search': Verdict.clientRejected});
    expect(UpdateDecision.decide(before: bad, after: bad).action, UpdateAction.notFixable);
  });

  test('si las propuestas rompen algo que iba bien, no se aplican', () {
    final d = UpdateDecision.decide(
      before: _all(Verdict.ok, {'search': Verdict.clientRejected}),
      after: _all(Verdict.ok, {'watch': Verdict.structure}),
    );
    expect(d.action, UpdateAction.notFixable);
    expect(d.reason, contains('watch'));
  });

  test('un fallo de estructura sin clientes rechazados no se arregla con versiones', () {
    final d = UpdateDecision.decide(before: _all(Verdict.ok, {'watch': Verdict.structure}), after: _all(Verdict.ok, {'watch': Verdict.structure}));
    expect(d.action, UpdateAction.notFixable);
    expect(d.reason, contains('estructura'));
  });

  test('con comprobaciones inconclusas no se decide', () {
    expect(UpdateDecision.decide(before: _all(Verdict.inconclusive), after: _all(Verdict.ok)).action, UpdateAction.undecided);
    final d = UpdateDecision.decide(
      before: _all(Verdict.ok, {'search': Verdict.clientRejected}),
      after: _all(Verdict.ok, {'watch': Verdict.inconclusive}),
    );
    expect(d.action, UpdateAction.undecided);
  });

  test('--force aplica las propuestas si con ellas todo pasa', () {
    expect(UpdateDecision.decide(before: _all(Verdict.ok), after: _all(Verdict.ok), force: true).action, UpdateAction.apply);
    expect(
      UpdateDecision.decide(before: _all(Verdict.ok), after: _all(Verdict.ok, {'analysis': Verdict.clientRejected}), force: true).action,
      UpdateAction.notFixable,
    );
  });
}
