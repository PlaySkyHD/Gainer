import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/body/waist_import_ledger.dart';

import 'waist_import_oracle.dart';

const _yesterday = '2026-12-11';
const _today = '2026-12-12';

const OracleTape _early = (id: 'early', cm: 80, hour: 0);
const OracleTape _late = (id: 'late', cm: 81, hour: 9);
const OracleTape _sameTime = (id: 'same-time', cm: 82, hour: 9);

/// Ein Tag in Apple Health und in Gainer; [zoneShifted] rückt die Messung kurz
/// nach Mitternacht auf den Vortag.
class _World {
  final tapes = <OracleTape>[];
  bool zoneShifted = false;
  WaistImportLedger ledger = WaistImportLedger.parse(null);
  final stored = <String, double?>{};
  final oracle = WaistImportOracle();

  void toggle(OracleTape tape) {
    if (!tapes.remove(tape)) tapes.add(tape);
  }

  void enter(double? cm) => stored[_today] = oracle.stored[_today] = cm;

  Map<String, List<OracleTape>> get _visible {
    final days = <String, List<OracleTape>>{};
    for (final tape in tapes) {
      final day = zoneShifted && tape == _early ? _yesterday : _today;
      (days[day] ??= []).add(tape);
    }
    return days;
  }

  void run() {
    final visible = _visible;
    visible.forEach((day, tapes) {
      final candidate = _candidate(day, tapes);
      if (ledger.takesOver(candidate, stored[day])) {
        stored[day] = candidate.latestCm;
      }
      ledger = ledger.noted(candidate, stored[day]);
    });
    // Wie nach einem Neustart: nur, was gespeichert ist, zählt.
    ledger = WaistImportLedger.parse(jsonDecode(jsonEncode(ledger.toJson())));
    oracle.run(visible);
  }

  HealthWaistCandidate _candidate(String day, List<OracleTape> tapes) {
    var latest = tapes.first;
    for (final tape in tapes.skip(1)) {
      if (tape.hour >= latest.hour) latest = tape;
    }
    return (
      localDate: day,
      latestId: latest.id,
      latestCm: latest.cm,
      latestAtUtc: DateTime.utc(2026, 12, 12, latest.hour),
      probeIds: {for (final tape in tapes) tape.id},
      valuesOfDay: {for (final tape in tapes) tape.cm},
    );
  }
}

final _steps = <String, void Function(_World)>{
  'frühe Messung kommt oder geht': (world) => world.toggle(_early),
  'späte Messung kommt oder geht': (world) => world.toggle(_late),
  'zeitgleiche Messung kommt oder geht': (world) => world.toggle(_sameTime),
  'Eingabe 75': (world) => world.enter(75),
  'Eingabe wie die späte Messung': (world) => world.enter(_late.cm),
  'geleert': (world) => world.enter(null),
  'Zeitzone wechselt': (world) => world.zoneShifted = !world.zoneShifted,
};

void main() {
  test('alle Folgen aus fünf Schritten ergeben das Soll der Tabelle', () {
    const length = 5;
    final names = _steps.keys.toList();
    var sequences = 1;
    for (var i = 0; i < length; i++) {
      sequences *= names.length;
    }
    for (var number = 0; number < sequences; number++) {
      final world = _World();
      final done = <String>[];
      for (var i = 0, rest = number; i < length; i++) {
        final name = names[rest % names.length];
        rest ~/= names.length;
        done.add(name);
        _steps[name]!(world);
        world.run();
        for (final day in const [_yesterday, _today]) {
          if (world.stored[day] != world.oracle.stored[day]) {
            fail(
              '$day: ${world.stored[day]} statt '
              '${world.oracle.stored[day]} nach ${done.join(' → ')}',
            );
          }
        }
      }
    }
  });
}
